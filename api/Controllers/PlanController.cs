// [PLAN KODU] Planlar: listeden bütçeye göre plan oluşturma (plan motoru), planları listeleme, görüntüleme ve silme.
using DiyetButcemApi.Data;
using DiyetButcemApi.DTOs;
using DiyetButcemApi.Helpers;
using DiyetButcemApi.Models;
using DiyetButcemApi.Planlama;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;

namespace DiyetButcemApi.Controllers;

[ApiController]
[Route("api/planlar")]
[Authorize(Policy = Politika.EpostaDogrulanmis)]
public class PlanController(AppDbContext db, ILogger<PlanController> logger) : ControllerBase
{
    private const string PlanYokMesaji = "Plan bulunamadı. Silinmiş olabilir.";

    /// <summary>Kullanıcının planları, en yenisi önce.</summary>
    [HttpGet]
    [ProducesResponseType<List<PlanOzetYaniti>>(StatusCodes.Status200OK)]
    public async Task<ActionResult<List<PlanOzetYaniti>>> Listele()
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        return await db.DiyetPlani.AsNoTracking()
            .Where(p => p.KullaniciId == kullaniciId && !p.Silindi)
            .OrderByDescending(p => p.OlusturmaTarihi).ThenByDescending(p => p.DiyetPlaniId)
            .Take(50)
            .Select(p => new PlanOzetYaniti(p.DiyetPlaniId, p.DiyetListesiId, p.DiyetListesi.Baslik, p.BaslangicTarihi,
                p.GunSayisi, p.Butce, p.TahminiMaliyet, p.OlusturmaTarihi))
            .ToListAsync();
    }

    [HttpGet("{id:int}")]
    [ProducesResponseType<PlanYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<PlanYaniti>> Getir(int id)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        var plan = await PlanYukle(id, kullaniciId, []);
        return plan is null ? NotFound(new { mesaj = PlanYokMesaji }) : Ok(plan);
    }

    /// <summary>
    /// Listeden plan oluşturur: alerjen ve kesin kaçınılan besinler çıkar ya da aynı gruptan benzeriyle değişir,
    /// sevilmeyenler mümkünse değişir, plan bütçeyi aşıyorsa pahalı besinler daha ucuz benzerleriyle değişir.
    /// Telefon "Idempotency-Key" başlığında bir GUID gönderir; aynı anahtarla gelen ikinci istek yeni plan açmaz,
    /// ilk planı döner (bağlantı koptuğunda tekrar denemek güvenli olsun diye).
    /// </summary>
    [HttpPost]
    [ProducesResponseType<PlanYaniti>(StatusCodes.Status201Created)]
    [ProducesResponseType<PlanYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<PlanYaniti>> Olustur(
        PlanOlusturIstegi istek,
        [FromHeader(Name = "Idempotency-Key")] string? istekAnahtari)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        var anahtar = Guid.NewGuid();
        if (!string.IsNullOrWhiteSpace(istekAnahtari) && !Guid.TryParse(istekAnahtari, out anahtar))
        {
            return BadRequest(new { mesaj = "Idempotency-Key bir GUID olmalı." });
        }

        if (await AyniIstektekiPlan(kullaniciId, anahtar) is int oncekiId)
        {
            return await PlanYanitiDon(oncekiId, kullaniciId);
        }

        var liste = await db.DiyetListesi.AsNoTracking()
            .Include(l => l.ListeKalemi)
            .SingleOrDefaultAsync(l => l.DiyetListesiId == istek.DiyetListesiId && l.KullaniciId == kullaniciId && !l.Silindi);
        if (liste is null)
        {
            return NotFound(new { mesaj = "Liste bulunamadı. Silinmiş olabilir." });
        }

        var kullanici = await db.Kullanici.AsNoTracking()
            .Include(k => k.KullaniciTercih)
            .Include(k => k.Alerjen)
            .Include(k => k.KullaniciSevmedigi)
            .AsSplitQuery()
            .SingleOrDefaultAsync(k => k.KullaniciId == kullaniciId);
        if (kullanici is null)
        {
            return Unauthorized();
        }

        var tercih = kullanici.KullaniciTercih;
        if (tercih is null || tercih.Butce is not decimal donemButcesi)
        {
            return BadRequest(new { mesaj = "Plan için önce Profil sekmesinden bütçeni gir." });
        }

        // Bütçe profildeki döneme göredir (haftalık ya da aylık); planın gün sayısına çevrilir.
        var donemGunu = tercih.Donem == "Ay" ? 30m : 7m;
        var butce = Math.Round(donemButcesi * istek.GunSayisi / donemGunu, 2, MidpointRounding.AwayFromZero);

        var besinler = await PlanBesinleri();
        var sonuc = PlanMotoru.Olustur(new PlanIstegi(
            liste.ListeKalemi
                .Select(k => new PlanListeKalemi(k.ListeKalemiId, k.Ogun, k.HamMetin, k.BesinId, k.Gram, k.SecenekNo, k.Sira))
                .ToList(),
            liste.DiyetTuru,
            istek.GunSayisi,
            butce,
            kullanici.Alerjen.Select(a => a.AlerjenId).ToList(),
            kullanici.KullaniciSevmedigi.Where(s => !s.Kesin).Select(s => s.BesinId).ToList(),
            kullanici.KullaniciSevmedigi.Where(s => s.Kesin).Select(s => s.BesinId).ToList()), besinler);

        if (sonuc.Kalemler.Count == 0)
        {
            return BadRequest(new
            {
                mesaj = "Bu listeden plan çıkmadı: " + (sonuc.Uyarilar.Count > 0
                    ? string.Join(" ", sonuc.Uyarilar)
                    : "listede plana alınabilecek kalem yok.")
            });
        }

        var plan = new DiyetPlani
        {
            KullaniciId = kullaniciId,
            DiyetListesiId = liste.DiyetListesiId,
            BaslangicTarihi = istek.BaslangicTarihi ?? DateOnly.FromDateTime(DateTime.UtcNow.AddHours(3)),
            GunSayisi = istek.GunSayisi,
            Butce = butce,
            TahminiMaliyet = sonuc.TahminiMaliyet,
            IstekAnahtari = anahtar
        };
        foreach (var k in sonuc.Kalemler)
        {
            plan.PlanKalemi.Add(new PlanKalemi
            {
                GunNo = k.GunNo,
                Ogun = k.Ogun,
                BesinId = k.BesinId,
                Gram = k.Gram,
                Maliyet = k.Maliyet,
                ListeKalemiId = k.ListeKalemiId,
                DegisimNedeni = k.DegisimNedeni,
                Sira = k.Sira
            });
        }

        db.DiyetPlani.Add(plan);
        try
        {
            await db.SaveChangesAsync();
        }
        catch (DbUpdateException ex) when (ex.InnerException is SqlException { Number: 2601 or 2627 })
        {
            // Aynı anahtarla iki istek aynı anda geldi: ilki kaydetti, o döner.
            if (await AyniIstektekiPlan(kullaniciId, anahtar) is int ilkId)
            {
                return await PlanYanitiDon(ilkId, kullaniciId);
            }

            throw;
        }

        logger.LogInformation("Plan {PlanId}: {Gun} gün, {Kalem} kalem, maliyet {Maliyet} / bütçe {Butce}.",
            plan.DiyetPlaniId, plan.GunSayisi, sonuc.Kalemler.Count, sonuc.TahminiMaliyet, butce);
        return CreatedAtAction(nameof(Getir), new { id = plan.DiyetPlaniId },
            await PlanYukle(plan.DiyetPlaniId, kullaniciId, sonuc.Uyarilar));
    }

    [HttpDelete("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Sil(int id)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        var silinen = await db.DiyetPlani
            .Where(p => p.DiyetPlaniId == id && p.KullaniciId == kullaniciId && !p.Silindi)
            .ExecuteUpdateAsync(s => s.SetProperty(p => p.Silindi, true));
        return silinen == 0 ? NotFound(new { mesaj = PlanYokMesaji }) : NoContent();
    }

    private async Task<int?> AyniIstektekiPlan(int kullaniciId, Guid anahtar) => await db.DiyetPlani.AsNoTracking()
        .Where(p => p.KullaniciId == kullaniciId && p.IstekAnahtari == anahtar)
        .Select(p => (int?)p.DiyetPlaniId)
        .SingleOrDefaultAsync();

    /// <summary>Aynı anahtarla daha önce oluşturulmuş plan (silinmişse 404).</summary>
    private async Task<ActionResult<PlanYaniti>> PlanYanitiDon(int id, int kullaniciId)
    {
        var plan = await PlanYukle(id, kullaniciId, []);
        return plan is null ? NotFound(new { mesaj = PlanYokMesaji }) : Ok(plan);
    }

    /// <summary>Plan motorunun ihtiyaç duyduğu besin bilgileri: etkin besinler, alerjenleri ve 100 g fiyatı.</summary>
    private async Task<Dictionary<int, PlanBesini>> PlanBesinleri()
    {
        var satirlar = await db.Besin.AsNoTracking()
            .Where(b => b.Aktif)
            .Select(b => new
            {
                b.BesinId, b.Ad, b.BesinGrubuId, b.Kcal100, b.Protein100, b.Yag100, b.Karb100,
                b.KetoUygun, b.Vejetaryen, b.Vegan, b.PaketFiyat, b.PaketGram,
                Alerjenler = b.Alerjen.Select(a => a.AlerjenId).ToList()
            })
            .ToListAsync();

        return satirlar.ToDictionary(b => b.BesinId, b => new PlanBesini(
            b.BesinId, b.Ad, b.BesinGrubuId, b.Kcal100, b.Protein100, b.Yag100, b.Karb100,
            b.KetoUygun, b.Vejetaryen, b.Vegan,
            b.PaketFiyat is decimal fiyat && b.PaketGram is decimal gram && gram > 0 ? fiyat / gram * 100 : null,
            b.Alerjenler));
    }

    private async Task<PlanYaniti?> PlanYukle(int id, int kullaniciId, IReadOnlyList<string> uyarilar)
    {
        var plan = await db.DiyetPlani.AsNoTracking()
            .Where(p => p.DiyetPlaniId == id && p.KullaniciId == kullaniciId && !p.Silindi)
            .Select(p => new
            {
                p.DiyetPlaniId, p.DiyetListesiId, ListeBaslik = p.DiyetListesi.Baslik, p.BaslangicTarihi, p.GunSayisi,
                p.Butce, p.TahminiMaliyet, p.OlusturmaTarihi
            })
            .SingleOrDefaultAsync();
        if (plan is null)
        {
            return null;
        }

        var kalemler = await db.PlanKalemi.AsNoTracking()
            .Where(k => k.DiyetPlaniId == id)
            .OrderBy(k => k.GunNo).ThenBy(k => k.Sira).ThenBy(k => k.PlanKalemiId)
            .Select(k => new PlanKalemiYaniti(
                k.PlanKalemiId,
                k.GunNo,
                k.Ogun,
                k.BesinId,
                k.Besin.Ad,
                k.Gram,
                k.Maliyet,
                k.Besin.PaketFiyat != null,
                k.DegisimNedeni,
                k.DegisimNedeni != null && k.ListeKalemi != null && k.ListeKalemi.Besin != null ? k.ListeKalemi.Besin.Ad : null,
                k.ListeKalemi != null ? k.ListeKalemi.HamMetin : null,
                k.Sira))
            .ToListAsync();

        return new PlanYaniti(plan.DiyetPlaniId, plan.DiyetListesiId, plan.ListeBaslik, plan.BaslangicTarihi,
            plan.GunSayisi, plan.Butce, plan.TahminiMaliyet, plan.OlusturmaTarihi, kalemler, uyarilar);
    }
}
