// [KİMLİK KODU] Kayıt, giriş, Google ile giriş, oturum yenileme, çıkış, "ben kimim", e-posta doğrulama, şifre
// sıfırlama ve hesap silme uçları.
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
public class AuthController(
    AppDbContext db,
    TokenService tokenService,
    DogrulamaKoduServisi kodServisi,
    GoogleAyarlari googleAyarlari,
    GoogleKimlikDogrulayici googleDogrulayici,
    HesapSilici hesapSilici,
    ILogger<AuthController> logger) : ControllerBase
{
    private const string UyeYetkisi = "Uye";
    private const string AyniEpostaMesaji = "Bu e-posta ile açılmış bir hesap var. Giriş yapmayı dene.";

    // Şifre sıfırlamada ve web'den hesap silmede hangi hatanın olduğu söylenmez: e-postanın kayıtlı olup olmadığı
    // buradan anlaşılmasın.
    private const string GecersizSifirlamaKoduMesaji = "Kod hatalı ya da süresi dolmuş. Yeni kod isteyebilirsin.";

    // Hesabın Google ile açılıp açılmadığı da söylenmez; ipucu herkese aynı gösterilir.
    private const string HataliGirisMesaji =
        "E-posta ya da şifre hatalı. Hesabını Google ile açtıysan \"Google ile devam et\" düğmesini kullan.";

    /// <summary>
    /// Yeni üye kaydı. Kayıt başarılıysa kullanıcı doğrudan oturum açmış olur ve e-postasına doğrulama kodu gider.
    /// Profil, liste ve plan uçları e-posta doğrulanana kadar 403 döner.
    /// </summary>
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

        // Kod gitmese de kayıt geçerlidir: uygulamadaki doğrulama ekranında "Kodu tekrar gönder" var.
        var gonderim = await kodServisi.GonderAsync(kullanici, KodAmaci.EpostaDogrulama);
        if (gonderim.Durum != GonderimDurumu.Gonderildi)
        {
            logger.LogWarning("Kayıttan sonra doğrulama kodu gönderilemedi ({Durum}). Kullanıcı: {KullaniciId}",
                gonderim.Durum, kullanici.KullaniciId);
        }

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

        // Yalnızca Google ile açılmış hesabın şifresi yoktur; bu hesaplara şifreyle girilemez.
        if (kullanici?.SifreSalt is not { } salt || kullanici.SifreHash is not { } kayitliOzet
            || !PasswordHelper.Dogrula(istek.Sifre, salt, kayitliOzet))
        {
            // Hangisinin yanlış olduğunu söylemiyoruz.
            return Unauthorized(new { mesaj = HataliGirisMesaji });
        }

        return Ok(await OturumAc(kullanici, kullanici.Yetki.Ad));
    }

    /// <summary>
    /// Google ile giriş ya da kayıt. Telefon, Google'dan aldığı kimlik belgesini (ID token) gönderir.
    /// - Bu Google hesabı daha önce bir hesaba bağlandıysa o hesapla oturum açılır.
    /// - Bağlı değilse ve aynı e-postayla açılmış bir hesap varsa Google hesabı ona bağlanır.
    /// - Hiçbiri yoksa yeni hesap açılır (201). Google e-postayı doğruladığı için ayrıca kod gerekmez.
    /// </summary>
    [HttpPost("google")]
    [EnableRateLimiting(HizSiniri.Kimlik)]
    [ProducesResponseType<TokenYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType<TokenYaniti>(StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    [ProducesResponseType(StatusCodes.Status503ServiceUnavailable)]
    public async Task<ActionResult<TokenYaniti>> Google(GoogleGirisIstegi istek, CancellationToken iptal)
    {
        if (!googleAyarlari.Tanimli)
        {
            return StatusCode(StatusCodes.Status503ServiceUnavailable,
                new { mesaj = "Google ile giriş şu an kapalı. E-posta ve şifreyle devam et." });
        }

        GoogleKimligi? kimlik;
        try
        {
            kimlik = await googleDogrulayici.DogrulaAsync(istek.IdToken, iptal);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            // Google'ın anahtar listesine ulaşılamadı (ağ sorunu).
            logger.LogWarning(ex, "Google kimlik belgesi doğrulanırken Google'a ulaşılamadı.");
            return StatusCode(StatusCodes.Status503ServiceUnavailable,
                new { mesaj = "Google'a şu an ulaşılamıyor. Biraz sonra tekrar dene." });
        }

        if (kimlik is null)
        {
            return Unauthorized(new { mesaj = "Google ile giriş doğrulanamadı. Tekrar dene." });
        }

        if (!kimlik.EpostaDogrulandi)
        {
            return Unauthorized(new { mesaj = "Google hesabının e-postası doğrulanmamış. E-posta ve şifreyle kayıt ol." });
        }

        var email = EpostaDuzenle(kimlik.Email);
        var kullanici = await db.Kullanici.Include(k => k.Yetki)
                .SingleOrDefaultAsync(k => k.GoogleId == kimlik.GoogleId, iptal)
            ?? await db.Kullanici.Include(k => k.Yetki).SingleOrDefaultAsync(k => k.Email == email, iptal);

        var yeniHesap = kullanici is null;
        if (kullanici is null)
        {
            var uyeYetkisi = await db.Yetki.SingleOrDefaultAsync(y => y.Ad == UyeYetkisi, iptal)
                ?? throw new InvalidOperationException(
                    "Yetki tablosunda 'Uye' satırı yok. veritabani/02_temel_veri.sql çalıştırılmalı.");

            kullanici = new Kullanici
            {
                AdSoyad = GoogleAdi(kimlik.Ad, email),
                Email = email,
                GoogleId = kimlik.GoogleId,
                EpostaDogrulandi = true,
                YetkiId = uyeYetkisi.YetkiId,
                Yetki = uyeYetkisi,
                KullaniciTercih = new KullaniciTercih { Donem = "Hafta" }
            };
            db.Kullanici.Add(kullanici);
        }
        else if (kullanici.GoogleId is null)
        {
            // Aynı e-postayla şifreli bir hesap var: Google hesabı ona bağlanır. E-posta hiç doğrulanmadıysa
            // şifreyi koyan kişinin bu e-postanın sahibi olduğu kanıtlanmamıştır; o şifre ve açık oturumlar
            // silinir (başkasının adına önceden açılmış hesaba karşı). Sahibi isterse "Şifremi unuttum" ile
            // yeni şifre koyar.
            if (!kullanici.EpostaDogrulandi)
            {
                kullanici.SifreSalt = null;
                kullanici.SifreHash = null;
                await OturumlariKapat(kullanici.KullaniciId);
            }

            kullanici.GoogleId = kimlik.GoogleId;
            kullanici.EpostaDogrulandi = true;
        }
        else if (kullanici.GoogleId != kimlik.GoogleId)
        {
            return Conflict(new { mesaj = "Bu e-postanın hesabı başka bir Google hesabına bağlı. O hesapla dene." });
        }

        try
        {
            await db.SaveChangesAsync(iptal);
        }
        catch (DbUpdateException ex) when (ex.InnerException is SqlException { Number: 2601 or 2627 })
        {
            // Aynı Google hesabıyla aynı anda iki istek geldi; ikincisi tekrar denediğinde girer.
            return Conflict(new { mesaj = "Hesabın şu an oluşturuluyor. Birkaç saniye sonra tekrar dene." });
        }

        var yanit = await OturumAc(kullanici, kullanici.Yetki.Ad);
        return yeniHesap ? CreatedAtAction(nameof(Ben), yanit) : Ok(yanit);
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
            await OturumlariKapat(kayit.KullaniciId);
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
        var kullanici = await GirisYapanKullanici(izle: false);

        // Token geçerli ama hesap silinmişse oturum yok sayılır.
        if (kullanici is null)
        {
            return Unauthorized();
        }

        return Ok(Yanit(kullanici, kullanici.Yetki.Ad));
    }

    /// <summary>
    /// E-posta doğrulama kodunu (yeniden) gönderir. Aynı kişiye 60 saniyede bir ve 24 saatte en fazla 5 kod gider;
    /// fazlasında 429 ve Retry-After döner.
    /// </summary>
    [Authorize]
    [HttpPost("dogrulama-kodu-gonder")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    [ProducesResponseType(StatusCodes.Status429TooManyRequests)]
    [ProducesResponseType(StatusCodes.Status503ServiceUnavailable)]
    public async Task<IActionResult> DogrulamaKoduGonder()
    {
        var kullanici = await GirisYapanKullanici(izle: false);
        if (kullanici is null)
        {
            return Unauthorized();
        }

        if (kullanici.EpostaDogrulandi)
        {
            return Conflict(new { mesaj = "E-postan zaten doğrulanmış." });
        }

        return GonderimYaniti(await kodServisi.GonderAsync(kullanici, KodAmaci.EpostaDogrulama));
    }

    /// <summary>
    /// E-postaya gelen kodu kontrol eder. Doğruysa e-posta doğrulanmış olur ve yeni token'lar döner
    /// (yeni erişim token'ında eposta_dogrulandi = true).
    /// </summary>
    [Authorize]
    [HttpPost("eposta-dogrula")]
    [ProducesResponseType<TokenYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<TokenYaniti>> EpostaDogrula(EpostaDogrulaIstegi istek)
    {
        var kullanici = await GirisYapanKullanici(izle: true);
        if (kullanici is null)
        {
            return Unauthorized();
        }

        // Zaten doğrulanmışsa (ör. başka bir telefondan) güncel token'lar verilir.
        if (!kullanici.EpostaDogrulandi)
        {
            var sonuc = await kodServisi.KontrolEtAsync(kullanici.KullaniciId, KodAmaci.EpostaDogrulama, istek.Kod);
            if (sonuc.Durum != KodDurumu.Dogru)
            {
                return BadRequest(new { mesaj = KodHataMesaji(sonuc) });
            }

            kullanici.EpostaDogrulandi = true;
        }

        // OturumAc, EpostaDogrulandi değişikliğini de kaydeder.
        return Ok(await OturumAc(kullanici, kullanici.Yetki.Ad));
    }

    /// <summary>
    /// "Şifremi unuttum": e-posta kayıtlıysa şifre sıfırlama kodu gönderir. E-posta kayıtlı olsun olmasın yanıt
    /// 204'tür; böylece bir e-postanın kayıtlı olup olmadığı bu uçtan öğrenilemez. Yalnızca sunucunun
    /// 10 dakikalık e-posta sınırı doluysa herkese 503 ve Retry-After döner.
    /// </summary>
    [HttpPost("sifre-sifirlama-kodu")]
    [EnableRateLimiting(HizSiniri.Kimlik)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status503ServiceUnavailable)]
    public async Task<IActionResult> SifreSifirlamaKodu(SifreSifirlamaKoduIstegi istek)
    {
        // Pencere kontrolü kullanıcı aranmadan yapılır: yanıt e-postanın kayıtlı olup olmadığına bağlı olmasın.
        if (await kodServisi.PencereBeklemesiAsync() is int bekle)
        {
            return GonderimYaniti(new GonderimSonucu(GonderimDurumu.GenelSinir, bekle));
        }

        var email = EpostaDuzenle(istek.Email);
        var kullanici = await db.Kullanici.AsNoTracking().SingleOrDefaultAsync(k => k.Email == email);
        if (kullanici is not null)
        {
            var gonderim = await kodServisi.GonderAsync(kullanici, KodAmaci.SifreSifirlama);
            if (gonderim.Durum != GonderimDurumu.Gonderildi)
            {
                logger.LogInformation("Şifre sıfırlama kodu gönderilmedi ({Durum}). Kullanıcı: {KullaniciId}",
                    gonderim.Durum, kullanici.KullaniciId);
            }
        }

        return NoContent();
    }

    /// <summary>
    /// Kodla yeni şifre belirler. Telefonlardaki bütün oturumlar kapanır, bu telefona yeni token'lar döner.
    /// Kod e-postaya geldiği için e-posta da doğrulanmış sayılır.
    /// </summary>
    [HttpPost("sifre-sifirla")]
    [EnableRateLimiting(HizSiniri.Kimlik)]
    [ProducesResponseType<TokenYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<TokenYaniti>> SifreSifirla(SifreSifirlaIstegi istek)
    {
        var email = EpostaDuzenle(istek.Email);
        var kullanici = await db.Kullanici
            .Include(k => k.Yetki)
            .SingleOrDefaultAsync(k => k.Email == email);
        if (kullanici is null)
        {
            return BadRequest(new { mesaj = GecersizSifirlamaKoduMesaji });
        }

        var sonuc = await kodServisi.KontrolEtAsync(kullanici.KullaniciId, KodAmaci.SifreSifirlama, istek.Kod);
        if (sonuc.Durum != KodDurumu.Dogru)
        {
            return BadRequest(new { mesaj = GecersizSifirlamaKoduMesaji });
        }

        var (salt, ozet) = PasswordHelper.Uret(istek.YeniSifre);
        kullanici.SifreSalt = salt;
        kullanici.SifreHash = ozet;
        kullanici.EpostaDogrulandi = true;

        // Şifreyi başkası biliyor olabilir: açık oturumların hepsi kapanır.
        await OturumlariKapat(kullanici.KullaniciId);
        return Ok(await OturumAc(kullanici, kullanici.Yetki.Ad));
    }

    /// <summary>
    /// Uygulamadan hesap silme (Profil → Hesabımı sil): hesap ve ona ait bütün veriler kalıcı olarak silinir.
    /// E-postası doğrulanmamış kullanıcı da silebilir. Geri alınamaz.
    /// </summary>
    [Authorize]
    [HttpDelete("hesap")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> HesabiSil(CancellationToken iptal)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        // Hesap zaten silinmişse (ör. web'den) token geçersiz sayılır.
        return await hesapSilici.SilAsync(kullaniciId, iptal) ? NoContent() : Unauthorized();
    }

    /// <summary>
    /// Web'deki hesap silme sayfası (/hesap-silme): e-posta kayıtlıysa hesap silme kodu gönderir. Uygulamaya artık
    /// giremeyen (ör. uygulamayı kaldırmış) kullanıcı da hesabını silebilsin diye. Yanıt, şifremi unuttumdaki gibi
    /// e-posta kayıtlı olsun olmasın 204'tür; yalnızca sunucunun 10 dakikalık e-posta sınırı doluysa 503 döner.
    /// </summary>
    [HttpPost("hesap-silme-kodu")]
    [EnableRateLimiting(HizSiniri.Kimlik)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status503ServiceUnavailable)]
    public async Task<IActionResult> HesapSilmeKodu(HesapSilmeKoduIstegi istek)
    {
        if (await kodServisi.PencereBeklemesiAsync() is int bekle)
        {
            return GonderimYaniti(new GonderimSonucu(GonderimDurumu.GenelSinir, bekle));
        }

        var email = EpostaDuzenle(istek.Email);
        var kullanici = await db.Kullanici.AsNoTracking().SingleOrDefaultAsync(k => k.Email == email);
        if (kullanici is not null)
        {
            var gonderim = await kodServisi.GonderAsync(kullanici, KodAmaci.HesapSilme);
            if (gonderim.Durum != GonderimDurumu.Gonderildi)
            {
                logger.LogInformation("Hesap silme kodu gönderilmedi ({Durum}). Kullanıcı: {KullaniciId}",
                    gonderim.Durum, kullanici.KullaniciId);
            }
        }

        return NoContent();
    }

    /// <summary>Web'deki hesap silme sayfası: kod doğruysa hesap ve ona ait bütün veriler kalıcı olarak silinir.</summary>
    [HttpPost("hesap-sil")]
    [EnableRateLimiting(HizSiniri.Kimlik)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> HesapSil(HesapSilIstegi istek, CancellationToken iptal)
    {
        var email = EpostaDuzenle(istek.Email);
        var kullanici = await db.Kullanici.AsNoTracking().SingleOrDefaultAsync(k => k.Email == email, iptal);
        if (kullanici is null)
        {
            return BadRequest(new { mesaj = GecersizSifirlamaKoduMesaji });
        }

        var sonuc = await kodServisi.KontrolEtAsync(kullanici.KullaniciId, KodAmaci.HesapSilme, istek.Kod);
        if (sonuc.Durum != KodDurumu.Dogru)
        {
            return BadRequest(new { mesaj = GecersizSifirlamaKoduMesaji });
        }

        await hesapSilici.SilAsync(kullanici.KullaniciId, iptal);
        return NoContent();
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

    /// <summary>Kullanıcının iptal edilmemiş bütün refresh token'larını iptal eder.</summary>
    private Task OturumlariKapat(int kullaniciId) => db.RefreshToken
        .Where(r => r.KullaniciId == kullaniciId && r.IptalTarihi == null)
        .ExecuteUpdateAsync(s => s.SetProperty(r => r.IptalTarihi, DateTime.UtcNow));

    /// <summary>Token'daki id'ye göre kullanıcı (yetkisiyle birlikte). Değiştirilecekse <paramref name="izle"/> true olmalı.</summary>
    private async Task<Kullanici?> GirisYapanKullanici(bool izle)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return null;
        }

        IQueryable<Kullanici> sorgu = db.Kullanici.Include(k => k.Yetki);
        if (!izle)
        {
            sorgu = sorgu.AsNoTracking();
        }

        return await sorgu.SingleOrDefaultAsync(k => k.KullaniciId == kullaniciId);
    }

    /// <summary>
    /// Kod gönderiminin sonucunu HTTP yanıtına çevirir. Beklenecek süre biliniyorsa Retry-After başlığında ve
    /// gövdedeki bekleSaniye'de gider; uygulama buna göre geri sayım gösterir.
    /// </summary>
    private IActionResult GonderimYaniti(GonderimSonucu sonuc)
    {
        switch (sonuc.Durum)
        {
            case GonderimDurumu.Gonderildi:
                return NoContent();
            case GonderimDurumu.Bekle:
            case GonderimDurumu.GunlukSinir:
                Response.Headers.RetryAfter = sonuc.BekleSaniye.ToString();
                var mesaj = sonuc.Durum == GonderimDurumu.Bekle
                    ? "Yeni kod istemek için biraz bekle."
                    : "Bugün için kod isteme hakkın doldu. Daha sonra tekrar dene.";
                return StatusCode(StatusCodes.Status429TooManyRequests,
                    new { mesaj, bekleSaniye = sonuc.BekleSaniye });
            case GonderimDurumu.GenelSinir:
                // Sunucunun 10 dakikalık sınırı: kullanıcının suçu değil, o yüzden 429 değil 503.
                Response.Headers.RetryAfter = sonuc.BekleSaniye.ToString();
                return StatusCode(StatusCodes.Status503ServiceUnavailable, new
                {
                    mesaj = "Şu an çok fazla kod isteniyor. Birkaç dakika sonra tekrar dene.",
                    bekleSaniye = sonuc.BekleSaniye
                });
            default:
                return StatusCode(StatusCodes.Status503ServiceUnavailable,
                    new { mesaj = "Şu an e-posta gönderemiyoruz. Biraz sonra tekrar dene." });
        }
    }

    private static string KodHataMesaji(KodKontrolSonucu sonuc) => sonuc.Durum switch
    {
        KodDurumu.Hatali => $"Kod hatalı. {sonuc.KalanDeneme} deneme hakkın kaldı.",
        KodDurumu.SuresiDoldu => "Kodun süresi doldu. Yeni kod iste.",
        KodDurumu.DenemeBitti => "Çok fazla hatalı deneme yaptın. Yeni kod iste.",
        _ => "Geçerli bir kod yok. Yeni kod iste."
    };

    /// <summary>
    /// Google'daki ad soyad; Google göndermediyse e-postanın @ öncesi. Kayıt kuralına uysun diye 2-100 karakter.
    /// </summary>
    private static string GoogleAdi(string? ad, string email)
    {
        var aday = string.IsNullOrWhiteSpace(ad) ? email.Split('@')[0] : ad.Trim();
        if (aday.Length > 100)
        {
            aday = aday[..100].TrimEnd();
        }

        return aday.Length >= 2 ? aday : "Kullanıcı";
    }

    private static KullaniciYaniti Yanit(Kullanici k, string rol) =>
        new(k.KullaniciId, k.AdSoyad, k.Email, rol, k.EpostaDogrulandi);

    // Türkçe "I/İ" sorunu olmasın diye kültürden bağımsız küçük harf.
    private static string EpostaDuzenle(string email) => email.Trim().ToLowerInvariant();
}
