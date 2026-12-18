// [PROFİL KODU] Ad soyad, bütçe, dönem, alerjiler ve sevmediği besinler. Yalnızca e-postasını doğrulamış kullanıcılar kullanabilir.
using DiyetButcemApi.Data;
using DiyetButcemApi.DTOs;
using DiyetButcemApi.Helpers;
using DiyetButcemApi.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DiyetButcemApi.Controllers;

[ApiController]
[Route("api/profil")]
[Authorize(Policy = Politika.EpostaDogrulanmis)]
[ProducesResponseType(StatusCodes.Status401Unauthorized)]
[ProducesResponseType(StatusCodes.Status403Forbidden)]
public class ProfilController(AppDbContext db) : ControllerBase
{
    /// <summary>Profil ekranının bilgileri.</summary>
    [HttpGet]
    [ProducesResponseType<ProfilYaniti>(StatusCodes.Status200OK)]
    public async Task<ActionResult<ProfilYaniti>> Getir()
    {
        var kullanici = await ProfilYukle(izle: false);
        return kullanici is null ? Unauthorized() : Ok(Yanit(kullanici));
    }

    /// <summary>Ad soyad, bütçe ve dönemi günceller.</summary>
    [HttpPut]
    [ProducesResponseType<ProfilYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<ProfilYaniti>> Guncelle(ProfilGuncelleIstegi istek)
    {
        var kullanici = await ProfilYukle(izle: true);
        if (kullanici is null)
        {
            return Unauthorized();
        }

        var tercih = Tercih(kullanici);
        kullanici.AdSoyad = istek.AdSoyad.Trim();
        // Kuruştan küçük kısım olmasın (veritabanında DECIMAL(10, 2)).
        tercih.Butce = istek.Butce is decimal butce ? Math.Round(butce, 2, MidpointRounding.AwayFromZero) : null;
        tercih.Donem = istek.Donem;
        tercih.GuncellemeTarihi = DateTime.UtcNow;
        await db.SaveChangesAsync();

        return Ok(Yanit(kullanici));
    }

    /// <summary>
    /// Alerjen listesini verilen listeyle değiştirir. Liste doluysa açık rıza (AcikRiza = true) zorunludur.
    /// Rıza geri alınırsa (AcikRiza = false, boş liste) kayıtlı alerjiler silinir.
    /// </summary>
    [HttpPut("alerjenler")]
    [ProducesResponseType<ProfilYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<ProfilYaniti>> AlerjenleriGuncelle(AlerjenGuncelleIstegi istek)
    {
        var idler = istek.AlerjenIdleri.Distinct().ToList();
        if (idler.Count > 0 && !istek.AcikRiza)
        {
            return BadRequest(new
            {
                mesaj = "Alerjilerini kaydedebilmemiz için açık rıza kutusunu işaretlemen gerekiyor."
            });
        }

        var secilenler = await db.Alerjen.Where(a => idler.Contains(a.AlerjenId)).ToListAsync();
        if (secilenler.Count != idler.Count)
        {
            return BadRequest(new { mesaj = "Listede olmayan bir alerjen seçildi. Sayfayı yenileyip tekrar dene." });
        }

        var kullanici = await ProfilYukle(izle: true);
        if (kullanici is null)
        {
            return Unauthorized();
        }

        kullanici.Alerjen.Clear();
        foreach (var alerjen in secilenler)
        {
            kullanici.Alerjen.Add(alerjen);
        }

        var tercih = Tercih(kullanici);
        tercih.AlerjiOnayi = secilenler.Count > 0;
        tercih.GuncellemeTarihi = DateTime.UtcNow;
        await db.SaveChangesAsync();

        return Ok(Yanit(kullanici));
    }

    /// <summary>
    /// Sevmediği besinleri verilen listeyle değiştirir; planlarda bu besinler önerilmez.
    /// Listede kalan besinlerin eklenme tarihi korunur.
    /// </summary>
    [HttpPut("sevmediklerim")]
    [ProducesResponseType<ProfilYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<ProfilYaniti>> SevmedikleriGuncelle(SevmedikGuncelleIstegi istek)
    {
        // Kesin işaretli besin listede yoksa da eklenir.
        var kesinler = (istek.KesinIdleri ?? []).ToHashSet();
        var idler = istek.BesinIdleri.Concat(kesinler).Distinct().ToList();
        var bulunan = await db.Besin.CountAsync(b => b.Aktif && idler.Contains(b.BesinId));
        if (bulunan != idler.Count)
        {
            return BadRequest(new { mesaj = "Listede olmayan bir besin seçildi. Sayfayı yenileyip tekrar dene." });
        }

        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        var mevcut = await db.KullaniciSevmedigi.Where(s => s.KullaniciId == kullaniciId).ToListAsync();
        db.KullaniciSevmedigi.RemoveRange(mevcut.Where(s => !idler.Contains(s.BesinId)));
        foreach (var kalan in mevcut.Where(s => idler.Contains(s.BesinId)))
        {
            kalan.Kesin = kesinler.Contains(kalan.BesinId);
        }

        var kalanlar = mevcut.Select(s => s.BesinId).ToHashSet();
        // EklenmeTarihi verilmez: veritabanı varsayılanı (SYSUTCDATETIME) yazar.
        db.KullaniciSevmedigi.AddRange(idler
            .Where(id => !kalanlar.Contains(id))
            .Select(id => new KullaniciSevmedigi { KullaniciId = kullaniciId, BesinId = id, Kesin = kesinler.Contains(id) }));
        await db.SaveChangesAsync();

        var kullanici = await ProfilYukle(izle: false);
        return kullanici is null ? Unauthorized() : Ok(Yanit(kullanici));
    }

    private async Task<Kullanici?> ProfilYukle(bool izle)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return null;
        }

        IQueryable<Kullanici> sorgu = db.Kullanici
            .Include(k => k.KullaniciTercih)
            .Include(k => k.Alerjen)
            .Include(k => k.KullaniciSevmedigi).ThenInclude(s => s.Besin).ThenInclude(b => b.BesinGrubu)
            .AsSplitQuery();
        if (!izle)
        {
            sorgu = sorgu.AsNoTracking();
        }

        return await sorgu.SingleOrDefaultAsync(k => k.KullaniciId == kullaniciId);
    }

    /// <summary>Kayıtta her kullanıcıya bir tercih satırı açılır; yine de yoksa burada oluşturulur.</summary>
    private static KullaniciTercih Tercih(Kullanici kullanici) =>
        kullanici.KullaniciTercih ??= new KullaniciTercih { Donem = "Hafta" };

    private static ProfilYaniti Yanit(Kullanici k)
    {
        var tercih = k.KullaniciTercih;
        return new ProfilYaniti(
            k.AdSoyad,
            k.Email,
            tercih?.Butce,
            tercih?.Donem ?? "Hafta",
            tercih?.AlerjiOnayi ?? false,
            k.Alerjen
                .OrderBy(a => a.Ad, Siralama.Turkce)
                .Select(a => new AlerjenYaniti(a.AlerjenId, a.Ad))
                .ToList(),
            k.KullaniciSevmedigi
                .OrderBy(s => s.Besin.Ad, Siralama.Turkce)
                .Select(s => new SevmedikYaniti(s.BesinId, s.Besin.Ad, s.Besin.BesinGrubu.Ad, s.Kesin))
                .ToList());
    }
}
