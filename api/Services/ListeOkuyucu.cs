// [LİSTE OKUYUCU] Fotoğraftan liste okuma: Gemini'ye verilen talimat ve gelen JSON'un liste kalemlerine çevrilmesi.
// Veritabanına ve ağa dokunmaz; ListeController kullanır.
using System.Globalization;
using System.Text.Json;
using DiyetButcemApi.DTOs;
using DiyetButcemApi.Helpers;
using DiyetButcemApi.Planlama;

namespace DiyetButcemApi.Services;

/// <summary>Eşleştirme için besin: adı ve ev ölçüleri ("1 su bardağı" = 206,3 g).</summary>
public sealed record OkumaBesini(int BesinId, string Ad, IReadOnlyList<(string Birim, decimal Gram)> Olculer);

/// <summary>Okumanın sonucu. ListeMi false ise fotoğrafta bir diyet listesi bulunamamıştır.</summary>
public sealed record OkunanListe(
    bool ListeMi,
    string? Baslik,
    string? DiyetTuru,
    List<ListeKalemiYaniti> Kalemler,
    List<string> Uyarilar);

public static class ListeOkuyucu
{
    public const int EnFazlaKalem = 150;

    /// <summary>Gemini'ye fotoğrafla birlikte giden talimat. Besin adları eşleştirme için listelenir.</summary>
    public static string Talimat(IEnumerable<string> besinAdlari) => $$"""
        Bu fotoğraf bir diyetisyenin verdiği günlük diyet listesi olmalı. Listeyi oku ve yalnızca şu biçimde bir JSON nesnesi döndür:

        {"listeMi": true, "baslik": "Zayıflama listesi", "diyetTuru": null, "cokGunlu": false, "kalemler": [{"ogun": "kahvalti", "metin": "1 su bardağı süt", "besin": "Süt (yarım yağlı)", "yemek": false, "miktar": 1, "birim": "su bardağı", "gram": 200, "secenek": 0}]}

        Kurallar:
        1. Fotoğraf bir diyet ya da beslenme listesi değilse ya da yazılar okunamayacak kadar küçük ya da bulanıksa {"listeMi": false, "baslik": null, "diyetTuru": null, "cokGunlu": false, "kalemler": []} döndür. Okuyamadığın bir satırı asla tahminle doldurma; yalnızca açıkça okuduğun satırları yaz.
        2. "baslik": listenin başlığı varsa o, yoksa null. Kişi adı yazma.
        3. "diyetTuru": liste açıkça ketojenik, vejetaryen ya da vegan bir diyetse "Ketojenik", "Vejetaryen" ya da "Vegan"; değilse null.
        4. "ogun": kahvaltı → "kahvalti"; sabah ara öğünü (kuşluk) → "ara1"; öğle → "ogle"; ikindi ara öğünü → "ara2"; akşam → "aksam"; gece ya da yatmadan önce → "gece". Adı belli olmayan tek bir ara öğün öğleden önceyse "ara1", sonraysa "ara2".
        5. Her yiyecek ayrı bir kalemdir: "2 dilim ekmek + 1 kibrit kutusu peynir" iki kalemdir. Kalemleri listedeki sırayla yaz. Liste günlere ayrılmışsa (1. gün, 2. gün, Pazartesi...) yalnızca ilk günü yaz ve "cokGunlu": true ver.
        6. "metin": kalemin listede yazdığı hâli, kısa ve aynen (en fazla 120 karakter).
        7. "veya", "ya da" ya da "/" ile ayrılmış seçeneklerin her birini ayrı kalem olarak yaz ve aynı öğün içinde aynı "secenek" numarasını ver (ilk seçenek grubu 1, ikincisi 2). Seçeneği olmayan kalemde "secenek": 0.
        8. "besin": kalemi aşağıdaki besin listesinden en uygun olanla eşleştir ve adını listede yazdığı gibi yaz. Tam karşılığı yoksa en yakınını seç (ör. "kepekli ekmek" için tam buğday ekmeği). Birçok besinden yapılmış bir yemeğin asıl besini listede varsa onu yaz ve "yemek": true ver (ör. "mercimek çorbası" → Kırmızı mercimek, "nohut yemeği" → Nohut, "kuru fasulye" yemeği → Kuru fasulye, "tavuk sote" → Tavuk göğsü). Asıl besini belli olmayan yemeklerde (ör. "sebze yemeği", "türlü") ve listede benzeri olmayan besinlerde null yaz. Yemek olmayan kalemlerde "yemek": false.
        9. "miktar" ve "birim": listede yazan sayı ve ölçü. "1 su bardağı" → 1 ve "su bardağı"; "100 g" → 100 ve "g"; "yarım ekmek" → 0.5 ve "adet"; "2 yumurta" → 2 ve "adet". Sayı yoksa "miktar": null, ölçü yoksa "birim": null. Sayıları JSON sayısı olarak yaz (1.5).
        10. "gram": listede gram ya da ml yazıyorsa o sayı; yazmıyorsa bu miktarın yaklaşık yenilebilir gramı (1 su bardağı süt ≈ 200, 1 orta elma ≈ 150, 1 ince dilim ekmek ≈ 25, 1 kibrit kutusu peynir ≈ 30, 1 yemek kaşığı zeytinyağı ≈ 10, 1 kase yoğurt ≈ 200, 4 yemek kaşığı pilav ≈ 100, 10 adet badem ≈ 12, 5 adet zeytin ≈ 20). Miktar "bol", "serbest" ya da "istediğin kadar" gibi belirsizse sebze ve yeşilliklerde 100 yaz. Yemeklerde ("yemek": true) "gram" yemeğin ağırlığı değil, porsiyondaki asıl besinin çiğ ya da kuru gramıdır (1 kase mercimek çorbası ≈ 40, 1 porsiyon nohut ya da kuru fasulye yemeği ≈ 60, 1 porsiyon tavuk sote ≈ 120). Gramı her kalem için doldur; yalnızca hiç tahmin edilemiyorsa null bırak.
        11. Su, şekersiz çay ve kahve gibi kalorisiz içecekleri; egzersiz ve genel önerileri ("bol su için", "tuzu azaltın") kalem olarak yazma.
        12. Ad, telefon, adres gibi kişisel bilgileri hiçbir alana yazma.

        Besin listesi (noktalı virgülle ayrılmış): {{string.Join("; ", besinAdlari)}}
        """;

    /// <summary>
    /// Gemini'nin JSON yanıtını liste kalemlerine çevirir: besin adlarını veritabanındaki besinlerle eşleştirir,
    /// gramı ev ölçülerinden hesaplar. JSON bozuksa ListeMi false döner.
    /// </summary>
    public static OkunanListe Coz(string metin, IReadOnlyList<OkumaBesini> besinler)
    {
        var bos = new OkunanListe(false, null, null, [], []);
        JsonDocument belge;
        try
        {
            belge = JsonDocument.Parse(KodBloguTemizle(metin));
        }
        catch (JsonException)
        {
            return bos;
        }

        using (belge)
        {
            var kok = belge.RootElement;
            if (kok.ValueKind != JsonValueKind.Object
                || (kok.TryGetProperty("listeMi", out var listeMi) && listeMi.ValueKind == JsonValueKind.False)
                || !kok.TryGetProperty("kalemler", out var kalemDizisi) || kalemDizisi.ValueKind != JsonValueKind.Array)
            {
                return bos;
            }

            var adla = new Dictionary<string, OkumaBesini>();
            foreach (var besin in besinler)
            {
                adla.TryAdd(Arama.Sadelestir(besin.Ad), besin);
            }

            var kalemler = new List<ListeKalemiYaniti>();
            var yemekler = new List<string>();
            var oncekiOgun = "kahvalti";
            foreach (var oge in kalemDizisi.EnumerateArray())
            {
                if (kalemler.Count >= EnFazlaKalem || oge.ValueKind != JsonValueKind.Object)
                {
                    continue;
                }

                var ogun = OgunBul(Metin(oge, "ogun")) ?? oncekiOgun;
                oncekiOgun = ogun;

                var besin = BesinBul(Metin(oge, "besin"), adla, besinler);
                var miktar = Sayi(oge, "miktar") is decimal m && m is > 0 and <= 10_000 ? Math.Round(m, 2) : (decimal?)null;
                var birim = Kisalt(Metin(oge, "birim"), 30);
                var tahmin = Sayi(oge, "gram") is decimal g && g is >= 1 and <= 5_000 ? Math.Round(g, 1) : (decimal?)null;
                decimal? gram;
                var yemek = besin is not null && oge.TryGetProperty("yemek", out var yemekMi)
                                              && yemekMi.ValueKind == JsonValueKind.True;
                if (yemek)
                {
                    // Yemek asıl besiniyle eklenir ("1 kase mercimek çorbası" → 40 g kırmızı mercimek). Ev ölçüsü yemeği
                    // ölçer, besini değil; o yüzden yalnızca modelin tahmini kullanılır ve miktar gram olarak yazılır.
                    gram = tahmin;
                    miktar = tahmin;
                    birim = tahmin is null ? null : "g";
                }
                else
                {
                    // Önce besinin kendi ev ölçüsü, sonra modelin tahmini, en son genel ölçü ("1 kase" ≈ 200 g).
                    gram = OlcuHesabi.Gram(miktar, birim, besin?.Olculer ?? []) is decimal hesap and > 0 and <= 5_000
                        ? hesap
                        : tahmin ?? OlcuHesabi.GenelGram(miktar, birim);
                }

                var hamMetin = Kisalt(Metin(oge, "metin"), 200) ?? HamMetinYap(miktar, birim, besin?.Ad);
                if (string.IsNullOrWhiteSpace(hamMetin))
                {
                    continue;
                }

                var secenek = Sayi(oge, "secenek") is decimal s && s is >= 0 and <= 20 ? (byte)s : (byte)0;
                kalemler.Add(new ListeKalemiYaniti(null, ogun, hamMetin, besin?.BesinId, besin?.Ad, miktar, birim, gram,
                    secenek, (short)kalemler.Count));
                if (yemek)
                {
                    yemekler.Add($"\"{hamMetin}\" → {besin!.Ad}" + (gram is decimal yg ? $" {yg.ToString("0.#", CultureInfo.GetCultureInfo("tr-TR"))} g" : ""));
                }
            }

            kalemler = SecenekleriDuzenle(kalemler);

            var uyarilar = new List<string>();
            if (kok.TryGetProperty("cokGunlu", out var cokGunlu) && cokGunlu.ValueKind == JsonValueKind.True)
            {
                uyarilar.Add("Bu liste birden çok güne ayrılmış; yalnızca ilk gün okundu. Diğer günlerdeki besinleri " +
                             "aynı öğüne \"veya\" seçeneği olarak ekleyebilirsin.");
            }

            var eslesmeyen = kalemler.Count(k => k.BesinId is null);
            if (eslesmeyen > 0)
            {
                uyarilar.Add($"{eslesmeyen} satırdaki yiyecek besin listemizde yok (ör. karışık sebze yemeği). " +
                             "Kırmızı satırlara dokunup en yakın besini seç ya da sil; seçmezsen plana alınmaz.");
            }

            if (yemekler.Count > 0)
            {
                uyarilar.Add($"{yemekler.Count} yemek asıl besiniyle eklendi: {string.Join("; ", yemekler.Take(3))}" +
                             (yemekler.Count > 3 ? $" ve {yemekler.Count - 3} tane daha" : "") +
                             ". Gram, yemekteki o besinin çiğ ya da kuru miktarıdır; gerekirse dokunup düzelt.");
            }

            var gramsiz = kalemler.Count(k => k.BesinId is not null && k.Gram is null);
            if (gramsiz > 0)
            {
                uyarilar.Add($"{gramsiz} satırın miktarı anlaşılamadı. Dokunup miktarını gir.");
            }

            var diyetTuru = Metin(kok, "diyetTuru") is "Ketojenik" or "Vejetaryen" or "Vegan" ? Metin(kok, "diyetTuru") : null;
            return new OkunanListe(kalemler.Count > 0, Kisalt(Metin(kok, "baslik"), 100), diyetTuru, kalemler, uyarilar);
        }
    }

    /// <summary>
    /// Aynı öğünde tek kalemi olan seçenek grubu seçenek değildir (0 olur); kalan gruplar 1'den başlayarak
    /// yeniden numaralanır. Hem okunan hem elle kaydedilen listelerde kullanılır.
    /// </summary>
    public static List<ListeKalemiYaniti> SecenekleriDuzenle(List<ListeKalemiYaniti> kalemler)
    {
        var sonuc = new List<ListeKalemiYaniti>(kalemler);
        var ogunler = Enumerable.Range(0, kalemler.Count)
            .Where(i => kalemler[i].SecenekNo > 0)
            .GroupBy(i => (kalemler[i].Ogun, kalemler[i].SecenekNo))
            .GroupBy(g => g.Key.Ogun);
        foreach (var ogunGruplari in ogunler)
        {
            byte yeniNo = 1;
            foreach (var grup in ogunGruplari.OrderBy(g => g.Min()))
            {
                var no = grup.Count() > 1 ? yeniNo++ : (byte)0;
                foreach (var i in grup)
                {
                    sonuc[i] = sonuc[i] with { SecenekNo = no };
                }
            }
        }

        return sonuc;
    }

    /// <summary>"1,5 su bardağı Süt" gibi; boş parçalar atlanır.</summary>
    public static string HamMetinYap(decimal? miktar, string? birim, string? besinAd)
    {
        var parcalar = new List<string>();
        if (miktar is decimal m)
        {
            parcalar.Add(m.ToString("0.##", CultureInfo.GetCultureInfo("tr-TR")));
        }

        if (!string.IsNullOrWhiteSpace(birim))
        {
            parcalar.Add(birim.Trim());
        }

        if (!string.IsNullOrWhiteSpace(besinAd))
        {
            parcalar.Add(besinAd.Trim());
        }

        var metin = string.Join(' ', parcalar);
        return metin.Length > 200 ? metin[..200] : metin;
    }

    private static OkumaBesini? BesinBul(string? ad, Dictionary<string, OkumaBesini> adla, IReadOnlyList<OkumaBesini> besinler)
    {
        var sade = Arama.Sadelestir(ad);
        if (sade.Length == 0)
        {
            return null;
        }

        if (adla.TryGetValue(sade, out var tam))
        {
            return tam;
        }

        // Model adı biraz farklı yazdıysa ("Süt" → "Süt (yarım yağlı)"): adı onunla başlayan ilk besin.
        return besinler
            .Select(b => (Besin: b, Sira: Arama.Sira(Arama.Sadelestir(b.Ad), sade)))
            .Where(x => x.Sira == 0)
            .OrderBy(x => x.Besin.Ad.Length)
            .Select(x => x.Besin)
            .FirstOrDefault();
    }

    private static string? OgunBul(string? ogun)
    {
        var sade = Arama.Sadelestir(ogun).Replace(" ", "").Replace("_", "");
        return sade switch
        {
            "kahvalti" or "sabah" or "sabahkahvaltisi" => "kahvalti",
            "ara1" or "araogun1" or "kusluk" or "sabaharaogunu" or "sabahara" => "ara1",
            "ogle" or "oglen" or "ogleyemegi" => "ogle",
            "ara2" or "araogun2" or "ikindi" or "ikindiaraogunu" or "ogledensonra" => "ara2",
            "aksam" or "aksamyemegi" => "aksam",
            "gece" or "yatmadanonce" or "geceara" or "ara3" or "araogun3" => "gece",
            _ => Ogunler.Hepsi.Contains(sade) ? sade : null
        };
    }

    private static string? Metin(JsonElement oge, string ad) =>
        oge.TryGetProperty(ad, out var deger) && deger.ValueKind == JsonValueKind.String ? deger.GetString()?.Trim() : null;

    /// <summary>Sayı ya da "1,5" gibi metin olarak gelmiş sayı.</summary>
    private static decimal? Sayi(JsonElement oge, string ad)
    {
        if (!oge.TryGetProperty(ad, out var deger))
        {
            return null;
        }

        if (deger.ValueKind == JsonValueKind.Number && deger.TryGetDecimal(out var sayi))
        {
            return sayi;
        }

        if (deger.ValueKind == JsonValueKind.String
            && decimal.TryParse(deger.GetString()?.Replace(',', '.'), NumberStyles.Number, CultureInfo.InvariantCulture,
                out var metinSayi))
        {
            return metinSayi;
        }

        return null;
    }

    private static string? Kisalt(string? metin, int enFazla)
    {
        if (string.IsNullOrWhiteSpace(metin))
        {
            return null;
        }

        metin = metin.Trim();
        return metin.Length > enFazla ? metin[..enFazla].TrimEnd() : metin;
    }

    /// <summary>Model yanıtı ```json ... ``` içine aldıysa çıkarır.</summary>
    private static string KodBloguTemizle(string metin)
    {
        var s = metin.Trim();
        if (!s.StartsWith("```", StringComparison.Ordinal))
        {
            return s;
        }

        var ilkSatirSonu = s.IndexOf('\n');
        var son = s.LastIndexOf("```", StringComparison.Ordinal);
        return ilkSatirSonu > 0 && son > ilkSatirSonu ? s[(ilkSatirSonu + 1)..son] : s;
    }
}
