// [PLAN KODU] Planlar: listeden bütçeye göre plan oluşturma (plan motoru), planları listeleme, görüntüleme ve silme;
// plandaki bir besini elle değiştirme ve planın alışveriş listesi.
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
    private const string KalemYokMesaji = "Plandaki bu besin bulunamadı. Planı yenileyip tekrar dene.";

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

    /// <summary>
    /// Planım'da bir besinin yerine konabilecek besinler (PlanMotoru.Secenekler), en uygunu önce. Gram, listedeki
    /// besinin kalorisini karşılayan miktardır; plan listedeki besini değiştirmişse ilk seçenek listedeki besindir.
    /// </summary>
    [HttpGet("{id:int}/kalemler/{kalemId:int}/secenekler")]
    [ProducesResponseType<KalemSecenekleriYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<KalemSecenekleriYaniti>> KalemSecenekleri(int id, int kalemId)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        var baglam = await KalemBaglami(id, kalemId, kullaniciId, izle: false);
        if (baglam is null)
        {
            return NotFound(new { mesaj = KalemYokMesaji });
        }

        var kalem = baglam.Kalem;
        var secenekler = PlanMotoru.Secenekler(baglam.Istek, baglam.Besinler);
        return new KalemSecenekleriYaniti(
            kalem.PlanKalemiId,
            kalem.BesinId,
            baglam.SimdikiAd,
            kalem.Gram,
            kalem.Maliyet,
            baglam.Besinler.GetValueOrDefault(kalem.BesinId)?.Fiyat100 is not null,
            baglam.Istek.AsilBesinId != kalem.BesinId && baglam.Besinler.TryGetValue(baglam.Istek.AsilBesinId, out var asil)
                ? asil.Ad
                : null,
            baglam.AyniKalemler.Count,
            secenekler
                .Select(s => new KalemSecenegiYaniti(s.BesinId, baglam.Besinler[s.BesinId].Ad, s.Gram, s.Maliyet,
                    s.ListedekiBesin, s.AyniTur))
                .ToList());
    }

    /// <summary>
    /// Plandaki besini kullanıcının seçtiği besinle değiştirir (DegisimNedeni = "Kullanici"; listedeki besine
    /// dönüldüyse boş). Yalnızca seçenekler ucundaki besinler kabul edilir. TumGunler true ise aynı liste satırının
    /// bütün günlerdeki kalemleri değişir. Planın tahmini maliyeti yeniden hesaplanır; plan döner.
    /// </summary>
    [HttpPut("{id:int}/kalemler/{kalemId:int}")]
    [ProducesResponseType<PlanYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<PlanYaniti>> KalemiDegistir(int id, int kalemId, KalemDegistirIstegi istek)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        var baglam = await KalemBaglami(id, kalemId, kullaniciId, izle: true);
        if (baglam is null)
        {
            return NotFound(new { mesaj = KalemYokMesaji });
        }

        var secim = PlanMotoru.Secenekler(baglam.Istek, baglam.Besinler, int.MaxValue)
            .FirstOrDefault(s => s.BesinId == istek.BesinId);
        if (secim is null)
        {
            return BadRequest(new { mesaj = "Bu besin bu kalemin yerine konamaz. Seçenekleri yenileyip tekrar dene." });
        }

        var eskiBesinId = baglam.Kalem.BesinId;
        List<PlanKalemi> hedefler = istek.TumGunler ? baglam.AyniKalemler : [baglam.Kalem];
        foreach (var hedef in hedefler)
        {
            hedef.BesinId = secim.BesinId;
            hedef.Gram = secim.Gram;
            hedef.Maliyet = secim.Maliyet ?? 0m;
            hedef.DegisimNedeni = secim.ListedekiBesin ? null : DegisimNedeni.Kullanici;
        }

        baglam.Plan.TahminiMaliyet = baglam.TumKalemler.Sum(k => k.Maliyet);

        if (istek.SevmediklereEkle
            && !await db.KullaniciSevmedigi.AnyAsync(s => s.KullaniciId == kullaniciId && s.BesinId == eskiBesinId))
        {
            // EklenmeTarihi verilmez: veritabanı varsayılanı yazar. Kesin değil; esnek bir tercih.
            db.KullaniciSevmedigi.Add(new KullaniciSevmedigi { KullaniciId = kullaniciId, BesinId = eskiBesinId });
        }

        try
        {
            await db.SaveChangesAsync();
        }
        catch (DbUpdateConcurrencyException)
        {
            return Conflict(new { mesaj = "Plan bu sırada başka bir yerde değişti. Planı yenileyip tekrar dene." });
        }

        logger.LogInformation("Plan {PlanId}: {Adet} kalem elle değişti ({Eski} → {Yeni}).",
            id, hedefler.Count, eskiBesinId, secim.BesinId);
        return Ok(await PlanYukle(id, kullaniciId, []));
    }

    /// <summary>
    /// Alışveriş listesi: planın ya da bir haftasının besinleri toplanır, markette alınacak miktara çevrilir
    /// (AlisverisHesabi) ve market sırasına göre gruplanır. hafta boşsa bütün plan; 1. hafta 1-7. günler, 2. hafta
    /// 8-14. günler... Tutar alınacak (yukarı yuvarlanmış) miktarın fiyatıdır.
    /// </summary>
    [HttpGet("{id:int}/alisveris")]
    [ProducesResponseType<AlisverisYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<AlisverisYaniti>> Alisveris(int id, [FromQuery] int? hafta)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        var plan = await db.DiyetPlani.AsNoTracking()
            .Where(p => p.DiyetPlaniId == id && p.KullaniciId == kullaniciId && !p.Silindi)
            .Select(p => new { p.DiyetPlaniId, ListeBaslik = p.DiyetListesi.Baslik, p.BaslangicTarihi, p.GunSayisi })
            .SingleOrDefaultAsync();
        if (plan is null)
        {
            return NotFound(new { mesaj = PlanYokMesaji });
        }

        short ilkGun = 1;
        var sonGun = plan.GunSayisi;
        if (hafta is int h)
        {
            var haftaSayisi = (plan.GunSayisi + 6) / 7;
            if (h < 1 || h > haftaSayisi)
            {
                return BadRequest(new { mesaj = $"Bu planda 1 ile {haftaSayisi} arasında hafta var." });
            }

            ilkGun = (short)((h - 1) * 7 + 1);
            sonGun = (short)Math.Min(h * 7, plan.GunSayisi);
        }

        var toplamlar = await db.PlanKalemi.AsNoTracking()
            .Where(k => k.DiyetPlaniId == id && k.GunNo >= ilkGun && k.GunNo <= sonGun)
            .GroupBy(k => k.BesinId)
            .Select(g => new { BesinId = g.Key, Gram = g.Sum(k => k.Gram) })
            .ToListAsync();
        var idler = toplamlar.Select(t => t.BesinId).ToList();
        var besinler = await db.Besin.AsNoTracking()
            .Where(b => idler.Contains(b.BesinId))
            .Select(b => new
            {
                b.BesinId,
                b.Ad,
                Grup = b.BesinGrubu.Ad,
                b.PaketGram,
                b.PaketFiyat,
                Olculer = b.BesinOlcu.Select(o => new { o.Birim, o.Gram }).ToList()
            })
            .ToDictionaryAsync(b => b.BesinId);

        var kalemler = toplamlar
            .Where(t => besinler.ContainsKey(t.BesinId))
            .Select(t =>
            {
                var b = besinler[t.BesinId];
                var alim = AlisverisHesabi.Hesapla(t.Gram, b.PaketGram, b.PaketFiyat,
                    b.Olculer.Select(o => (o.Birim, o.Gram)));
                return new AlisverisKalemiYaniti(b.BesinId, b.Ad, b.Grup, t.Gram, alim.Miktar, alim.Birim, alim.Tutar);
            })
            .OrderBy(k => AlisverisHesabi.GrupSira(k.Grup))
            .ThenBy(k => k.BesinAd, Siralama.Turkce)
            .ToList();

        return new AlisverisYaniti(plan.DiyetPlaniId, plan.ListeBaslik, plan.BaslangicTarihi, plan.GunSayisi, ilkGun,
            sonGun, kalemler.Sum(k => k.Tutar ?? 0m), kalemler.Any(k => k.Tutar is null), kalemler);
    }

    /// <summary>Elle değiştirmenin girdisi: plan, kalem, aynı liste satırının kalemleri ve plan motorunun isteği.</summary>
    private sealed record KalemBaglamiSonucu(
        DiyetPlani Plan,
        PlanKalemi Kalem,
        string SimdikiAd,
        List<PlanKalemi> AyniKalemler,
        List<PlanKalemi> TumKalemler,
        SecenekIstegi Istek,
        Dictionary<int, PlanBesini> Besinler);

    /// <summary>
    /// Değiştirilecek kalemin bağlamı. Asıl besin listedeki besindir (liste satırı silinmiş ya da besini değişmişse
    /// plandaki besin); asıl gram listedeki gramdır (yoksa plandaki gramdan kaloriye göre geri hesaplanır).
    /// </summary>
    private async Task<KalemBaglamiSonucu?> KalemBaglami(int planId, int kalemId, int kullaniciId, bool izle)
    {
        IQueryable<DiyetPlani> planlar = db.DiyetPlani.Include(p => p.DiyetListesi);
        IQueryable<PlanKalemi> kalemSorgusu = db.PlanKalemi.Include(k => k.ListeKalemi);
        if (!izle)
        {
            planlar = planlar.AsNoTracking();
            kalemSorgusu = kalemSorgusu.AsNoTracking();
        }

        var plan = await planlar
            .SingleOrDefaultAsync(p => p.DiyetPlaniId == planId && p.KullaniciId == kullaniciId && !p.Silindi);
        if (plan is null)
        {
            return null;
        }

        var tumKalemler = await kalemSorgusu.Where(k => k.DiyetPlaniId == planId).ToListAsync();
        var kalem = tumKalemler.SingleOrDefault(k => k.PlanKalemiId == kalemId);
        if (kalem is null)
        {
            return null;
        }

        var kullanici = await db.Kullanici.AsNoTracking()
            .Include(k => k.Alerjen)
            .Include(k => k.KullaniciSevmedigi)
            .AsSplitQuery()
            .SingleOrDefaultAsync(k => k.KullaniciId == kullaniciId);
        if (kullanici is null)
        {
            return null;
        }

        var listeBesinleri = await db.ListeKalemi.AsNoTracking()
            .Where(k => k.DiyetListesiId == plan.DiyetListesiId && k.BesinId != null)
            .Select(k => k.BesinId!.Value)
            .Distinct()
            .ToListAsync();
        var besinler = await PlanBesinleri();
        var simdikiAd = besinler.TryGetValue(kalem.BesinId, out var simdiki)
            ? simdiki.Ad
            : await db.Besin.Where(b => b.BesinId == kalem.BesinId).Select(b => b.Ad).SingleAsync();

        var listedeki = kalem.ListeKalemi;
        var asilId = listedeki?.BesinId is int listedekiId && besinler.ContainsKey(listedekiId) ? listedekiId : kalem.BesinId;
        decimal asilGram;
        if (asilId == kalem.BesinId)
        {
            asilGram = kalem.Gram;
        }
        else if (listedeki?.Gram is decimal listeGrami && listeGrami > 0)
        {
            asilGram = listeGrami;
        }
        else
        {
            asilGram = simdiki is not null && besinler[asilId].Kcal100 > 0 && simdiki.Kcal100 > 0
                ? Math.Round(kalem.Gram * simdiki.Kcal100 / besinler[asilId].Kcal100, 1, MidpointRounding.AwayFromZero)
                : kalem.Gram;
        }

        // "Bütün günlerde": listedeki aynı satırdan gelen ve aynı besini taşıyan kalemler (bu kalem dahil).
        var ayniKalemler = kalem.ListeKalemiId is int satirId
            ? tumKalemler.Where(k => k.ListeKalemiId == satirId && k.BesinId == kalem.BesinId).ToList()
            : tumKalemler.Where(k => k.ListeKalemiId == null && k.Ogun == kalem.Ogun && k.Sira == kalem.Sira
                                     && k.BesinId == kalem.BesinId).ToList();

        var istek = new SecenekIstegi(
            asilId,
            asilGram,
            kalem.BesinId,
            plan.DiyetListesi.DiyetTuru,
            listeBesinleri,
            kullanici.Alerjen.Select(a => a.AlerjenId).ToList(),
            kullanici.KullaniciSevmedigi.Where(s => !s.Kesin).Select(s => s.BesinId).ToList(),
            kullanici.KullaniciSevmedigi.Where(s => s.Kesin).Select(s => s.BesinId).ToList());
        return new KalemBaglamiSonucu(plan, kalem, simdikiAd, ayniKalemler, tumKalemler, istek, besinler);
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
