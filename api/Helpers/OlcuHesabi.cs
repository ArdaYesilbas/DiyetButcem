// [ÖLÇÜ HESABI] "1,5 su bardağı süt" gibi bir miktarı besinin ev ölçülerine göre grama çevirir.
namespace DiyetButcemApi.Helpers;

public static class OlcuHesabi
{
    private static readonly HashSet<string> GramBirimleri = ["g", "gr", "gram", "grm", "ml", "mililitre", "cc"];
    private static readonly HashSet<string> KiloBirimleri = ["kg", "kilo", "kilogram", "l", "lt", "litre"];

    /// <summary>
    /// Miktarın gramı. Birim gram/ml ise miktarın kendisi; besinin ev ölçülerinden biriyse ("su bardağı",
    /// "1 su bardağı" ya da "adet") miktar × o ölçünün gramı. Birim yoksa ve besinin "1 adet" ölçüsü varsa adet
    /// sayılır ("2 yumurta"). Hesaplanamazsa null.
    /// </summary>
    /// <param name="olculer">Besinin ev ölçüleri: Birim "1 su bardağı" biçimindedir.</param>
    public static decimal? Gram(decimal? miktar, string? birim, IEnumerable<(string Birim, decimal Gram)> olculer)
    {
        var sade = BirimSadelestir(birim);
        var adet = miktar ?? 1m;
        if (adet <= 0)
        {
            return null;
        }

        if (GramBirimleri.Contains(sade))
        {
            return miktar;
        }

        if (KiloBirimleri.Contains(sade))
        {
            return miktar * 1000;
        }

        var liste = olculer.ToList();
        if (sade.Length == 0)
        {
            // "2 yumurta": birim yazılmamış, sayı adet demek.
            sade = "adet";
            if (miktar is null)
            {
                return null;
            }
        }

        // Önce tam eşleşme, sonra "adet" → "adet (orta)" gibi baş eşleşmesi.
        foreach (var tamMi in new[] { true, false })
        {
            foreach (var (olcuBirimi, gram) in liste)
            {
                var olcu = BirimSadelestir(olcuBirimi);
                if (tamMi ? olcu == sade : olcu.StartsWith(sade + " ", StringComparison.Ordinal))
                {
                    return Math.Round(adet * gram, 1, MidpointRounding.AwayFromZero);
                }
            }
        }

        return null;
    }

    // Besinin kendi ölçüsü yoksa ve model gram tahmin etmediyse kullanılan yaklaşık genel ölçüler (g).
    private static readonly Dictionary<string, decimal> GenelOlculer = new()
    {
        ["su bardagi"] = 200, ["bardak"] = 200, ["cay bardagi"] = 100, ["kahve fincani"] = 70, ["fincan"] = 70,
        ["kase"] = 200, ["tabak"] = 200, ["porsiyon"] = 150, ["yemek kasigi"] = 15, ["tatli kasigi"] = 5,
        ["cay kasigi"] = 3, ["kibrit kutusu"] = 30, ["ince dilim"] = 25, ["dilim"] = 30, ["avuc"] = 30,
        ["bol"] = 100, ["serbest"] = 100
    };

    /// <summary>
    /// Genel ev ölçüsüyle yaklaşık gram ("1 kase" → 200 g). Besine özgü ölçü ve modelin tahmini yoksa son çare olarak
    /// kullanılır; kullanıcı düzenleme ekranında düzeltebilir. Ölçü tanınmazsa null.
    /// </summary>
    public static decimal? GenelGram(decimal? miktar, string? birim)
    {
        var sade = BirimSadelestir(birim);
        if (sade.Length == 0 || !GenelOlculer.TryGetValue(sade, out var gram))
        {
            return null;
        }

        var adet = miktar ?? 1m;
        return adet is > 0 and <= 100 ? Math.Round(adet * gram, 1, MidpointRounding.AwayFromZero) : null;
    }

    /// <summary>"1 Su Bardağı" → "su bardagi"; baştaki "1" atılır. Ölçünün kendisini karşılaştırmak için.</summary>
    public static string BirimSadelestir(string? birim)
    {
        var sade = Arama.Sadelestir(birim).TrimEnd('.');
        return sade.StartsWith("1 ", StringComparison.Ordinal) ? sade[2..] : sade;
    }

    /// <summary>Ekranda gösterilecek ölçü adı: "1 su bardağı" → "su bardağı".</summary>
    public static string BirimAdi(string olcuBirimi) =>
        olcuBirimi.StartsWith("1 ", StringComparison.Ordinal) ? olcuBirimi[2..] : olcuBirimi;
}
