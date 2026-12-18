// [LİSTE KODU] Diyet listeleri: listeleme, görüntüleme, elle ya da fotoğraftan kaydetme, düzenleme, silme ve
// fotoğraftan okuma (Gemini).
using DiyetButcemApi.Data;
using DiyetButcemApi.DTOs;
using DiyetButcemApi.Helpers;
using DiyetButcemApi.Models;
using DiyetButcemApi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DiyetButcemApi.Controllers;

[ApiController]
[Route("api/listeler")]
[Authorize(Policy = Politika.EpostaDogrulanmis)]
public class ListeController(
    AppDbContext db,
    GeminiIstemcisi gemini,
    YapayZekaAyarlari yapayZeka,
    ILogger<ListeController> logger) : ControllerBase
{
    private const int EnBuyukFotograf = 8 * 1024 * 1024;

    // Uzun kenarı bundan küçük fotoğraflarda (internetteki küçük resimler) yazı okunamaz; model tahmin edip
    // listede olmayan besinler yazabilir.
    private const int EnKucukKenar = 500;
    private const string ListeYokMesaji = "Liste bulunamadı. Silinmiş olabilir.";

    /// <summary>Kullanıcının listeleri, en yenisi önce.</summary>
    [HttpGet]
    [ProducesResponseType<List<ListeOzetYaniti>>(StatusCodes.Status200OK)]
    public async Task<ActionResult<List<ListeOzetYaniti>>> Listele()
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        return await db.DiyetListesi.AsNoTracking()
            .Where(l => l.KullaniciId == kullaniciId && !l.Silindi)
            .OrderByDescending(l => l.OlusturmaTarihi).ThenByDescending(l => l.DiyetListesiId)
            .Select(l => new ListeOzetYaniti(
                l.DiyetListesiId,
                l.Baslik,
                l.Kaynak,
                l.DiyetTuru,
                l.OlusturmaTarihi,
                l.ListeKalemi.Count,
                l.ListeKalemi.Count(k => k.BesinId == null || k.Gram == null)))
            .ToListAsync();
    }

    [HttpGet("{id:int}")]
    [ProducesResponseType<ListeYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<ListeYaniti>> Getir(int id)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        var yanit = await ListeYukle(id, kullaniciId);
        return yanit is null ? NotFound(new { mesaj = ListeYokMesaji }) : Ok(yanit);
    }

    /// <summary>Yeni liste: elle girilmiş ya da fotoğraftan okunup kullanıcının düzelttiği.</summary>
    [HttpPost]
    [ProducesResponseType<ListeYaniti>(StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<ListeYaniti>> Olustur(ListeKaydetIstegi istek)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        var (kalemler, hata) = await KalemleriHazirla(istek.Kalemler);
        if (hata is not null)
        {
            return BadRequest(new { mesaj = hata });
        }

        var liste = new DiyetListesi
        {
            KullaniciId = kullaniciId,
            Baslik = istek.Baslik.Trim(),
            Kaynak = istek.Kaynak,
            DiyetTuru = istek.DiyetTuru
        };
        foreach (var kalem in kalemler)
        {
            liste.ListeKalemi.Add(Yeni(kalem));
        }

        db.DiyetListesi.Add(liste);
        await db.SaveChangesAsync();

        return CreatedAtAction(nameof(Getir), new { id = liste.DiyetListesiId },
            await ListeYukle(liste.DiyetListesiId, kullaniciId));
    }

    /// <summary>
    /// Listeyi verilen hâliyle değiştirir: id'si gelen kalemler güncellenir, id'siz olanlar eklenir, gelmeyenler
    /// silinir. Eski planlar etkilenmez.
    /// </summary>
    [HttpPut("{id:int}")]
    [ProducesResponseType<ListeYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<ListeYaniti>> Guncelle(int id, ListeKaydetIstegi istek)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        var liste = await db.DiyetListesi
            .Include(l => l.ListeKalemi)
            .SingleOrDefaultAsync(l => l.DiyetListesiId == id && l.KullaniciId == kullaniciId && !l.Silindi);
        if (liste is null)
        {
            return NotFound(new { mesaj = ListeYokMesaji });
        }

        var (kalemler, hata) = await KalemleriHazirla(istek.Kalemler);
        if (hata is not null)
        {
            return BadRequest(new { mesaj = hata });
        }

        liste.Baslik = istek.Baslik.Trim();
        liste.DiyetTuru = istek.DiyetTuru;

        var mevcut = liste.ListeKalemi.ToDictionary(k => k.ListeKalemiId);
        var kalanIdler = new HashSet<int>();
        // Eski planlardaki "listede şu vardı" bağlantısı, kalemi silinen ya da besini değişen kalemlerde koparılır.
        var bagiKopacak = new List<int>();
        foreach (var kalem in kalemler)
        {
            if (kalem.ListeKalemiId is int kalemId && mevcut.TryGetValue(kalemId, out var eski) && kalanIdler.Add(kalemId))
            {
                if (eski.BesinId != kalem.BesinId)
                {
                    bagiKopacak.Add(kalemId);
                }

                eski.Ogun = kalem.Ogun;
                eski.HamMetin = kalem.HamMetin;
                eski.BesinId = kalem.BesinId;
                eski.Miktar = kalem.Miktar;
                eski.Birim = kalem.Birim;
                eski.Gram = kalem.Gram;
                eski.SecenekNo = kalem.SecenekNo;
                eski.Sira = kalem.Sira;
            }
            else
            {
                liste.ListeKalemi.Add(Yeni(kalem));
            }
        }

        var silinecekler = mevcut.Values.Where(k => !kalanIdler.Contains(k.ListeKalemiId)).ToList();
        bagiKopacak.AddRange(silinecekler.Select(k => k.ListeKalemiId));
        if (bagiKopacak.Count > 0)
        {
            await db.PlanKalemi
                .Where(p => p.ListeKalemiId != null && bagiKopacak.Contains(p.ListeKalemiId.Value))
                .ExecuteUpdateAsync(s => s.SetProperty(p => p.ListeKalemiId, (int?)null));
        }

        db.ListeKalemi.RemoveRange(silinecekler);
        await db.SaveChangesAsync();

        return Ok(await ListeYukle(id, kullaniciId));
    }

    /// <summary>Listeyi siler. Bu listeden yapılmış planlar durur (liste yalnızca gizlenir).</summary>
    [HttpDelete("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Sil(int id)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        var silinen = await db.DiyetListesi
            .Where(l => l.DiyetListesiId == id && l.KullaniciId == kullaniciId && !l.Silindi)
            .ExecuteUpdateAsync(s => s.SetProperty(l => l.Silindi, true));
        return silinen == 0 ? NotFound(new { mesaj = ListeYokMesaji }) : NoContent();
    }

    /// <summary>
    /// Diyet listesinin fotoğrafını okur ve kaydedilmemiş bir taslak döner; kullanıcı düzeltip POST ile kaydeder.
    /// Fotoğraf, içindeki konum ve cihaz bilgileri silinerek Gemini'ye gönderilir ve hiçbir yerde saklanmaz.
    /// Kişi başına günde 10 liste okunabilir (ayarlanabilir); fotoğrafta liste çıkmazsa hak düşmez. Liste çıkmayanlar
    /// dahil günde en fazla 30 deneme. Fazlasında 429.
    /// </summary>
    [HttpPost("oku")]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(EnBuyukFotograf + 64 * 1024)]
    [RequestFormLimits(MultipartBodyLengthLimit = EnBuyukFotograf + 64 * 1024)]
    [ProducesResponseType<ListeTaslagiYaniti>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status422UnprocessableEntity)]
    [ProducesResponseType(StatusCodes.Status429TooManyRequests)]
    [ProducesResponseType(StatusCodes.Status503ServiceUnavailable)]
    public async Task<ActionResult<ListeTaslagiYaniti>> Oku([FromForm] ListeOkuIstegi istek, CancellationToken iptal)
    {
        if (User.KullaniciId() is not int kullaniciId)
        {
            return Unauthorized();
        }

        if (!istek.Onay)
        {
            return BadRequest(new { mesaj = "Fotoğrafın okunması için onay vermen gerekiyor." });
        }

        if (!yapayZeka.Tanimli)
        {
            return StatusCode(StatusCodes.Status503ServiceUnavailable,
                new { mesaj = "Fotoğraftan okuma şu an kapalı. Listeni elle girebilirsin." });
        }

        if (istek.Fotograf is not { Length: > 0 } dosya)
        {
            return BadRequest(new { mesaj = "Fotoğraf gelmedi. Tekrar dene." });
        }

        if (dosya.Length > EnBuyukFotograf)
        {
            return BadRequest(new { mesaj = "Fotoğraf çok büyük (en fazla 8 MB)." });
        }

        byte[] ham;
        using (var akis = new MemoryStream((int)dosya.Length))
        {
            await dosya.CopyToAsync(akis, iptal);
            ham = akis.ToArray();
        }

        var temiz = GorselTemizleyici.Temizle(ham);
        if (temiz is null)
        {
            return BadRequest(new { mesaj = "Bu dosya okunamadı. JPEG ya da PNG bir fotoğraf seç." });
        }

        var (gorsel, tur) = temiz.Value;
        if (GorselTemizleyici.Boyut(gorsel) is var (genislik, yukseklik) && Math.Max(genislik, yukseklik) < EnKucukKenar)
        {
            return BadRequest(new
            {
                mesaj = $"Fotoğraf çok küçük ({genislik}×{yukseklik} piksel); yazılar okunamıyor. Listenin büyük ve net " +
                        "bir fotoğrafını seç."
            });
        }

        // Günlük sınırlar: ücretsiz Gemini katmanının günlük istek sınırı aşılmasın.
        var simdi = DateTime.UtcNow;
        var gunOnce = simdi.AddDays(-1);
        var ikiGunOnce = simdi.AddDays(-2);
        await db.ListeOkuma.Where(o => o.Tarih < ikiGunOnce).ExecuteDeleteAsync(iptal);

        var denemeler = await db.ListeOkuma.AsNoTracking()
            .Where(o => o.KullaniciId == kullaniciId && o.Tarih > gunOnce)
            .OrderBy(o => o.Tarih)
            .Select(o => new { o.Tarih, o.Basarili })
            .ToListAsync(iptal);
        var okunanlar = denemeler.Where(o => o.Basarili).Select(o => o.Tarih).ToList();
        if (okunanlar.Count >= yapayZeka.KisiBasinaGunluk)
        {
            return GunlukSinir(okunanlar, yapayZeka.KisiBasinaGunluk, simdi,
                $"Bugünlük fotoğraf okuma hakkın doldu (günde {yapayZeka.KisiBasinaGunluk} liste). Listeyi elle " +
                "girebilir ya da yarın tekrar deneyebilirsin.");
        }

        if (denemeler.Count >= yapayZeka.KisiBasinaDenemeGunluk)
        {
            return GunlukSinir(denemeler.Select(o => o.Tarih).ToList(), yapayZeka.KisiBasinaDenemeGunluk, simdi,
                "Bugün çok fazla fotoğraf denedin. Listeyi elle girebilir ya da yarın tekrar deneyebilirsin.");
        }

        if (await db.ListeOkuma.CountAsync(o => o.Tarih > gunOnce, iptal) >= yapayZeka.GunlukToplam)
        {
            return StatusCode(StatusCodes.Status503ServiceUnavailable,
                new { mesaj = "Fotoğraftan okuma bugün çok yoğun. Listeyi elle girebilir ya da yarın deneyebilirsin." });
        }

        var kayit = new ListeOkuma { KullaniciId = kullaniciId };
        db.ListeOkuma.Add(kayit);
        await db.SaveChangesAsync(iptal);

        var besinler = await OkumaBesinleri(iptal);
        var talimat = ListeOkuyucu.Talimat(besinler.Select(b => b.Ad));
        var sonuc = await gemini.GorselOkuAsync(talimat, gorsel, tur, iptal);
        // Bu okuma başarılı olursa hak bir azalır.
        var kalanHak = Math.Max(0, yapayZeka.KisiBasinaGunluk - okunanlar.Count - 1);

        switch (sonuc.Durum)
        {
            case GeminiDurumu.Tamam:
                break;
            case GeminiDurumu.KotaDoldu:
                return StatusCode(StatusCodes.Status503ServiceUnavailable, new
                {
                    mesaj = "Fotoğraftan okuma şu an çok yoğun. Birkaç dakika sonra dene ya da listeyi elle gir. " +
                            $"(Ayrıntı: {sonuc.Ayrinti})"
                });
            case GeminiDurumu.BosYanit:
                return UnprocessableEntity(new
                {
                    mesaj = "Bu fotoğraftan liste çıkaramadım. Listenin tamamı görünen, net bir fotoğraf çek ya da listeyi elle gir."
                });
            default:
                return StatusCode(StatusCodes.Status503ServiceUnavailable, new
                {
                    mesaj = "Okuma servisine şu an ulaşılamıyor. Biraz sonra dene ya da listeyi elle gir. " +
                            $"(Ayrıntı: {sonuc.Ayrinti})"
                });
        }

        var okunan = ListeOkuyucu.Coz(sonuc.Metin!, besinler);
        if (!okunan.ListeMi)
        {
            // Model uzun bir yanıt yazıp da liste çıkmadıysa biçim anlaşılamamıştır: nedenini görmek için yanıtın başı
            // günlüğe yazılır (listede kişisel bilgi olmaz, talimat bunu yasaklıyor).
            var metin = sonuc.Metin ?? "";
            logger.LogWarning("Fotoğrafta liste bulunamadı (model {Model}, yanıt {Uzunluk} karakter): {Bas}", sonuc.Model,
                metin.Length, metin.Length > 1500 ? metin[..1500] : metin);
            return UnprocessableEntity(new
            {
                mesaj = "Fotoğrafta bir diyet listesi bulamadım. Listenin tamamı görünen, net bir fotoğraf çek ya da listeyi elle gir."
            });
        }

        kayit.Basarili = true;
        await db.SaveChangesAsync(CancellationToken.None);

        var baslik = okunan.Baslik ?? $"Liste {TurkiyeSaati(simdi):dd.MM.yyyy}";
        return Ok(new ListeTaslagiYaniti(baslik, okunan.DiyetTuru, okunan.Kalemler, okunan.Uyarilar, kalanHak));
    }

    /// <summary>
    /// Günlük sınır doldu: 429 ve en eski sayılan okumanın 24 saati dolana kadar beklenecek süre.
    /// </summary>
    private ObjectResult GunlukSinir(List<DateTime> tarihler, int sinir, DateTime simdi, string mesaj)
    {
        // Sıralı listede sınırı dolduran en eski okuma düşünce yeni hak açılır.
        var bekle = Math.Max(60, (int)Math.Ceiling((tarihler[^sinir].AddDays(1) - simdi).TotalSeconds));
        Response.Headers.RetryAfter = bekle.ToString();
        return StatusCode(StatusCodes.Status429TooManyRequests, new { mesaj, bekleSaniye = bekle });
    }

    /// <summary>
    /// Gelen kalemleri doğrular ve kaydedilecek hâle getirir: besin var mı, gram ev ölçüsünden hesaplanabiliyor mu,
    /// ham metin boşsa doldurulur, tek kalemli seçenek grupları seçenek olmaktan çıkar.
    /// </summary>
    private async Task<(List<ListeKalemiYaniti> Kalemler, string? Hata)> KalemleriHazirla(List<ListeKalemiIstegi> gelen)
    {
        var besinIdleri = gelen.Where(k => k.BesinId is not null).Select(k => k.BesinId!.Value).Distinct().ToList();
        var besinler = await db.Besin.AsNoTracking()
            .Where(b => b.Aktif && besinIdleri.Contains(b.BesinId))
            .Select(b => new { b.BesinId, b.Ad, Olculer = b.BesinOlcu.Select(o => new { o.Birim, o.Gram }).ToList() })
            .ToDictionaryAsync(b => b.BesinId);
        if (besinler.Count != besinIdleri.Count)
        {
            return ([], "Listede olmayan bir besin seçildi. Sayfayı yenileyip tekrar dene.");
        }

        var kalemler = new List<ListeKalemiYaniti>();
        foreach (var k in gelen)
        {
            var besin = k.BesinId is int id ? besinler[id] : null;
            var birim = string.IsNullOrWhiteSpace(k.Birim) ? null : k.Birim.Trim();
            var hesap = OlcuHesabi.Gram(k.Miktar, birim,
                besin?.Olculer.Select(o => (o.Birim, o.Gram)) ?? []);
            var gram = hesap is > 0 and <= 5_000 ? hesap : k.Gram;
            var hamMetin = string.IsNullOrWhiteSpace(k.HamMetin)
                ? ListeOkuyucu.HamMetinYap(k.Miktar, birim, besin?.Ad)
                : k.HamMetin.Trim();
            if (hamMetin.Length == 0)
            {
                return ([], "Boş bir kalem var. Besin seç ya da kalemi sil.");
            }

            kalemler.Add(new ListeKalemiYaniti(k.ListeKalemiId, k.Ogun, hamMetin, besin?.BesinId, besin?.Ad, k.Miktar,
                birim, gram is decimal g ? Math.Round(g, 1, MidpointRounding.AwayFromZero) : null, k.SecenekNo,
                (short)kalemler.Count));
        }

        return (ListeOkuyucu.SecenekleriDuzenle(kalemler), null);
    }

    private static ListeKalemi Yeni(ListeKalemiYaniti k) => new()
    {
        Ogun = k.Ogun,
        HamMetin = k.HamMetin,
        BesinId = k.BesinId,
        Miktar = k.Miktar,
        Birim = k.Birim,
        Gram = k.Gram,
        SecenekNo = k.SecenekNo,
        Sira = k.Sira
    };

    private async Task<ListeYaniti?> ListeYukle(int id, int kullaniciId)
    {
        var liste = await db.DiyetListesi.AsNoTracking()
            .Where(l => l.DiyetListesiId == id && l.KullaniciId == kullaniciId && !l.Silindi)
            .Select(l => new { l.DiyetListesiId, l.Baslik, l.Kaynak, l.DiyetTuru, l.OlusturmaTarihi })
            .SingleOrDefaultAsync();
        if (liste is null)
        {
            return null;
        }

        var kalemler = await db.ListeKalemi.AsNoTracking()
            .Where(k => k.DiyetListesiId == id)
            .OrderBy(k => k.Sira).ThenBy(k => k.ListeKalemiId)
            .Select(k => new ListeKalemiYaniti(k.ListeKalemiId, k.Ogun, k.HamMetin, k.BesinId,
                k.Besin != null ? k.Besin.Ad : null, k.Miktar, k.Birim, k.Gram, k.SecenekNo, k.Sira))
            .ToListAsync();

        return new ListeYaniti(liste.DiyetListesiId, liste.Baslik, liste.Kaynak, liste.DiyetTuru, liste.OlusturmaTarihi,
            kalemler);
    }

    /// <summary>Etkin besinler ve ev ölçüleri (fotoğraftaki adları eşleştirmek için).</summary>
    private async Task<List<OkumaBesini>> OkumaBesinleri(CancellationToken iptal)
    {
        var besinler = await db.Besin.AsNoTracking()
            .Where(b => b.Aktif)
            .Select(b => new { b.BesinId, b.Ad, Olculer = b.BesinOlcu.Select(o => new { o.Birim, o.Gram }).ToList() })
            .ToListAsync(iptal);
        return besinler
            .OrderBy(b => b.Ad, Siralama.Turkce)
            .Select(b => new OkumaBesini(b.BesinId, b.Ad, b.Olculer.Select(o => (o.Birim, o.Gram)).ToList()))
            .ToList();
    }

    private static DateTime TurkiyeSaati(DateTime utc) => utc.AddHours(3);
}
