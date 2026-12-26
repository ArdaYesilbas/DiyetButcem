// [ALIŞVERİŞ HESABI] Plandaki toplam gramı markette alınacak miktara çevirir. Adetle alınanlar adet (yumurta,
// domates, simit), süt gibi sıvılar litre, diğerleri gram ya da kilogram olarak ve yukarı yuvarlanarak yazılır.
// Tutar, alınacak (yuvarlanmış) miktarın fiyatıdır. Veritabanına dokunmaz; PlanController kullanır.
using DiyetButcemApi.Helpers;

namespace DiyetButcemApi.Planlama;

/// <summary>Alınacak miktar: Miktar ve Birim ekranda yazılır ("12 adet", "1,4 kg"); Gram yenilebilir gramdır.</summary>
public sealed record AlimMiktari(decimal Miktar, string Birim, decimal Gram, decimal? Tutar);

public static class AlisverisHesabi
{
    // Besin verisinde süt, kefir ve ayranın 1 litresi 1031,3 g yazılır (paket gramı); bunlar litreyle gösterilir.
    private const decimal LitreGrami = 1031.3m;

    // Adetle gösterilecek en küçük ölçü: karides (6 g) ya da midye (16 g) adetle sayılmaz.
    private const decimal EnAzAdetGrami = 40m;

    // Adet ölçüsü seçilirken öncelik: orta boy, sonra düz "adet", sonra büyük ve küçük.
    private static readonly string[] AdetOncelik = ["adet (orta)", "adet", "adet (buyuk)", "adet (kucuk)"];

    /// <summary>Alışveriş listesinde grupların sırası: önce manav, sonra kasap ve şarküteri, sonra kuru gıda.</summary>
    private static readonly string[] GrupSirasi =
    [
        "Sebze", "Meyve", "Et, tavuk, balık ve yumurta", "Süt ve yoğurt", "Peynir", "Tahıl ve ekmek", "Kurubaklagil",
        "Yağ, zeytin ve yağlı tohum", "İçecek", "Şeker ve tatlılar"
    ];

    /// <summary>Grubun listedeki sırası; tanınmayan grup en sona.</summary>
    public static int GrupSira(string grup)
    {
        var sira = Array.IndexOf(GrupSirasi, grup);
        return sira < 0 ? GrupSirasi.Length : sira;
    }

    /// <summary>
    /// Plandaki toplam gramın (yenilebilir kısım) markette alınacak miktarı ve fiyatı.
    /// </summary>
    /// <param name="gram">Plandaki toplam gram.</param>
    /// <param name="paketGram">Fiyatın ait olduğu miktarın yenilebilir gramı (Besin.PaketGram).</param>
    /// <param name="paketFiyat">O miktarın fiyatı (Besin.PaketFiyat).</param>
    /// <param name="olculer">Besinin ev ölçüleri ("1 adet (orta)", 123 g gibi).</param>
    public static AlimMiktari Hesapla(decimal gram, decimal? paketGram, decimal? paketFiyat,
        IEnumerable<(string Birim, decimal Gram)> olculer)
    {
        decimal miktar;
        decimal alimGrami;
        string birim;

        if (AdetGrami(olculer) is decimal adetGrami)
        {
            // Küçük pay (%2): yuvarlama artığı yüzünden bir adet fazla çıkmasın (20,01 adet → 20).
            miktar = Math.Max(1, Math.Ceiling(gram / adetGrami - 0.02m));
            alimGrami = miktar * adetGrami;
            birim = "adet";
        }
        else if (paketGram is decimal litreMi && Math.Abs(litreMi - LitreGrami) < 0.5m)
        {
            miktar = Math.Max(0.1m, Math.Ceiling(gram / LitreGrami * 10 - 0.02m) / 10);
            alimGrami = miktar * LitreGrami;
            birim = "L";
        }
        else
        {
            // 100 g'a kadar 10 g, 1 kg'a kadar 50 g, üstünde 100 g adımla yukarı yuvarlanır.
            var adim = gram < 100 ? 10m : gram < 1000 ? 50m : 100m;
            alimGrami = Math.Max(adim, Math.Ceiling(gram / adim - 0.001m) * adim);
            (miktar, birim) = alimGrami >= 1000 ? (alimGrami / 1000, "kg") : (alimGrami, "g");
        }

        decimal? tutar = paketGram is decimal paket && paket > 0 && paketFiyat is decimal fiyat
            ? Math.Round(alimGrami * fiyat / paket, 2, MidpointRounding.AwayFromZero)
            : null;
        return new AlimMiktari(miktar, birim, Math.Round(alimGrami, 1, MidpointRounding.AwayFromZero), tutar);
    }

    /// <summary>Besinin adet ölçüsünün gramı (orta boy önce); adet ölçüsü yoksa ya da çok küçükse null.</summary>
    private static decimal? AdetGrami(IEnumerable<(string Birim, decimal Gram)> olculer)
    {
        var adetler = olculer
            .Select(o => (Birim: OlcuHesabi.BirimSadelestir(o.Birim), o.Gram))
            .Where(o => (o.Birim == "adet" || o.Birim.StartsWith("adet (", StringComparison.Ordinal)) && o.Gram >= EnAzAdetGrami)
            .ToList();
        if (adetler.Count == 0)
        {
            return null;
        }

        foreach (var tercih in AdetOncelik)
        {
            foreach (var (birim, gram) in adetler)
            {
                if (birim == tercih)
                {
                    return gram;
                }
            }
        }

        return adetler[0].Gram;
    }
}
