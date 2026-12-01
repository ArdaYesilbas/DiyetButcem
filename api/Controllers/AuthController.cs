// [KİMLİK KODU] Kayıt, giriş, oturum yenileme, çıkış ve "ben kimim" uçları.
using System.Security.Claims;
using DiyetButcemApi.Data;
using DiyetButcemApi.DTOs;
using DiyetButcemApi.Helpers;
using DiyetButcemApi.Models;
using DiyetButcemApi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;

namespace DiyetButcemApi.Controllers;

[ApiController]
[Route("api/auth")]
public class AuthController(AppDbContext db, TokenService tokenService) : ControllerBase
{
    private const string UyeYetkisi = "Uye";
    private const string AyniEpostaMesaji = "Bu e-posta ile açılmış bir hesap var. Giriş yapmayı dene.";

    /// <summary>Yeni üye kaydı. Kayıt başarılıysa kullanıcı doğrudan oturum açmış olur.</summary>
    [HttpPost("kayit")]
    [EnableRateLimiting(HizSiniri.Kimlik)]
    [ProducesResponseType<TokenYaniti>(StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<TokenYaniti>> Kayit(KayitIstegi istek)
    {
        var email = EpostaDuzenle(istek.Email);
        if (await db.Kullanici.AnyAsync(k => k.Email == email))
        {
            return Conflict(new { mesaj = AyniEpostaMesaji });
        }

        var uyeYetkisi = await db.Yetki.SingleOrDefaultAsync(y => y.Ad == UyeYetkisi)
            ?? throw new InvalidOperationException(
                "Yetki tablosunda 'Uye' satırı yok. veritabani/02_temel_veri.sql çalıştırılmalı.");

        var (salt, ozet) = PasswordHelper.Uret(istek.Sifre);
        var kullanici = new Kullanici
        {
            AdSoyad = istek.AdSoyad.Trim(),
            Email = email,
            SifreSalt = salt,
            SifreHash = ozet,
            YetkiId = uyeYetkisi.YetkiId,
            // Bütçe ve alerjiler profil ekranında girilir; şimdilik yalnızca varsayılan dönem.
            KullaniciTercih = new KullaniciTercih { Donem = "Hafta" }
        };
        db.Kullanici.Add(kullanici);

        try
        {
            await db.SaveChangesAsync();
        }
        catch (DbUpdateException ex) when (ex.InnerException is SqlException { Number: 2601 or 2627 })
        {
            // Aynı e-postayla aynı anda iki istek gelirse veritabanındaki benzersizlik kuralı yakalar.
            return Conflict(new { mesaj = AyniEpostaMesaji });
        }

        var yanit = await OturumAc(kullanici, uyeYetkisi.Ad);
        return CreatedAtAction(nameof(Ben), yanit);
    }

    /// <summary>E-posta ve şifreyle giriş.</summary>
    [HttpPost("login")]
    [EnableRateLimiting(HizSiniri.Kimlik)]
    [ProducesResponseType<TokenYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<TokenYaniti>> Giris(GirisIstegi istek)
    {
        var email = EpostaDuzenle(istek.Email);
        var kullanici = await db.Kullanici
            .Include(k => k.Yetki)
            .SingleOrDefaultAsync(k => k.Email == email);

        if (kullanici is null || !PasswordHelper.Dogrula(istek.Sifre, kullanici.SifreSalt, kullanici.SifreHash))
        {
            // Hangisinin yanlış olduğunu söylemiyoruz.
            return Unauthorized(new { mesaj = "E-posta ya da şifre hatalı." });
        }

        return Ok(await OturumAc(kullanici, kullanici.Yetki.Ad));
    }

    /// <summary>Erişim token'ının süresi dolunca uygulama refresh token ile yenisini alır.</summary>
    [HttpPost("yenile")]
    [ProducesResponseType<TokenYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<TokenYaniti>> Yenile(RefreshTokenIstegi istek)
    {
        var ozet = TokenService.Ozetle(istek.RefreshToken);
        var kayit = await db.RefreshToken
            .Include(r => r.Kullanici).ThenInclude(k => k.Yetki)
            .SingleOrDefaultAsync(r => r.TokenHash == ozet);

        if (kayit is null || kayit.BitisTarihi <= DateTime.UtcNow)
        {
            return Unauthorized(new { mesaj = "Oturumun süresi doldu. Tekrar giriş yap." });
        }

        if (kayit.IptalTarihi is not null)
        {
            // Daha önce kullanılmış bir token yeniden geldi; çalınmış olabilir.
            // Güvenlik için kullanıcının açık olan bütün oturumları kapatılır.
            await db.RefreshToken
                .Where(r => r.KullaniciId == kayit.KullaniciId && r.IptalTarihi == null)
                .ExecuteUpdateAsync(s => s.SetProperty(r => r.IptalTarihi, DateTime.UtcNow));
            return Unauthorized(new { mesaj = "Güvenlik nedeniyle oturumun kapatıldı. Tekrar giriş yap." });
        }

        // Token rotasyonu: kullanılan refresh token iptal edilir, yerine yenisi verilir.
        kayit.IptalTarihi = DateTime.UtcNow;
        return Ok(await OturumAc(kayit.Kullanici, kayit.Kullanici.Yetki.Ad));
    }

    /// <summary>Çıkış: telefondaki refresh token iptal edilir. Erişim token'ı süresi dolunca kendiliğinden geçersizleşir.</summary>
    [HttpPost("cikis")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<IActionResult> Cikis(RefreshTokenIstegi istek)
    {
        var ozet = TokenService.Ozetle(istek.RefreshToken);
        await db.RefreshToken
            .Where(r => r.TokenHash == ozet && r.IptalTarihi == null)
            .ExecuteUpdateAsync(s => s.SetProperty(r => r.IptalTarihi, DateTime.UtcNow));
        return NoContent();
    }

    /// <summary>Token'ın sahibi olan kullanıcının bilgileri. Uygulama açılışta oturumu bununla kontrol eder.</summary>
    [Authorize]
    [HttpGet("me")]
    [ProducesResponseType<KullaniciYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<KullaniciYaniti>> Ben()
    {
        if (!int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var kullaniciId))
        {
            return Unauthorized();
        }

        var kullanici = await db.Kullanici
            .AsNoTracking()
            .Include(k => k.Yetki)
            .SingleOrDefaultAsync(k => k.KullaniciId == kullaniciId);

        // Token geçerli ama hesap silinmişse oturum yok sayılır.
        if (kullanici is null)
        {
            return Unauthorized();
        }

        return Ok(Yanit(kullanici, kullanici.Yetki.Ad));
    }

    /// <summary>Erişim token'ı ve yeni bir refresh token üretir; refresh token'ın özetini veritabanına yazar.</summary>
    private async Task<TokenYaniti> OturumAc(Kullanici kullanici, string rol)
    {
        // Süresi dolmuş eski refresh token'lar silinir; tablo gereksiz büyümez.
        var simdi = DateTime.UtcNow;
        await db.RefreshToken
            .Where(r => r.KullaniciId == kullanici.KullaniciId && r.BitisTarihi < simdi)
            .ExecuteDeleteAsync();

        var (erisimTokeni, erisimBitis) = tokenService.ErisimTokeniUret(kullanici, rol);
        var refreshToken = TokenService.RefreshTokenUret();

        db.RefreshToken.Add(new RefreshToken
        {
            KullaniciId = kullanici.KullaniciId,
            TokenHash = TokenService.Ozetle(refreshToken),
            BitisTarihi = tokenService.RefreshBitisi()
        });
        await db.SaveChangesAsync();

        return new TokenYaniti(erisimTokeni, erisimBitis, refreshToken, Yanit(kullanici, rol));
    }

    private static KullaniciYaniti Yanit(Kullanici k, string rol) => new(k.KullaniciId, k.AdSoyad, k.Email, rol);

    // Türkçe "I/İ" sorunu olmasın diye kültürden bağımsız küçük harf.
    private static string EpostaDuzenle(string email) => email.Trim().ToLowerInvariant();
}
