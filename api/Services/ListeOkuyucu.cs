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

    /// <summary>
    /// Gemini'ye fotoğrafla birlikte giden talimat. Besin adları eşleştirme için listelenir. Kalemler, alan adları
    /// tekrar etmesin diye öğün öğün ve sıralı dizi olarak istenir: okumanın süresini en çok yanıtın uzunluğu belirliyor
    /// (18 Aralık 2026: 1.872 token 44 sn sürdü), bu biçim yanıtı neredeyse yarıya indirir.
    /// </summary>
    public static string Talimat(IEnumerable<string> besinAdlari) => $$$"""
        Bu fotoğraf bir diyetisyenin verdiği günlük diyet listesi olmalı. Listeyi oku ve yalnızca şu biçimde, boşluksuz tek satır bir JSON nesnesi döndür:

        {"listeMi":true,"baslik":"Zayıflama listesi","diyetTuru":null,"cokGunlu":false,"ogunler":{"kahvalti":[["1 su bardağı süt","Süt (yarım yağlı)",0,1,"su bardağı",200,0]],"ogle":[["1 kase mercimek çorbası","Kırmızı mercimek",1,1,"kase",40,0]]}}

        "ogunler" içindeki her kalem şu sırayla 7 değerli bir dizidir: [metin, besin, yemek, miktar, birim, gram, secenek].

        Kurallar:
        1. Fotoğraf bir diyet ya da beslenme listesi değilse ya da yazılar okunamayacak kadar küçük ya da bulanıksa {"listeMi":false,"baslik":null,"diyetTuru":null,"cokGunlu":false,"ogunler":{}} döndür. Okuyamadığın bir satırı asla tahminle doldurma; yalnızca açıkça okuduğun satırları yaz.
        2. "baslik": listenin başlığı varsa o, yoksa null. Kişi adı yazma.
        3. "diyetTuru": liste açıkça ketojenik, vejetaryen ya da vegan bir diyetse "Ketojenik", "Vejetaryen" ya da "Vegan"; değilse null.
        4. "ogunler" anahtarları: kahvaltı → "kahvalti"; sabah ara öğünü (kuşluk) → "ara1"; öğle → "ogle"; ikindi ara öğünü → "ara2"; akşam → "aksam"; gece ya da yatmadan önce → "gece". Adı belli olmayan tek bir ara öğün öğleden önceyse "ara1", sonraysa "ara2". Boş öğünü yazma.
        5. Her yiyecek ayrı bir kalemdir: "2 dilim ekmek + 1 kibrit kutusu peynir" iki kalemdir. Kalemleri listedeki sırayla yaz. Liste günlere ayrılmışsa (1. gün, 2. gün, Pazartesi...) yalnızca ilk günü yaz ve "cokGunlu": true ver.
        6. metin: kalemin listede yazdığı hâli, kısa ve aynen (en fazla 120 karakter).
        7. secenek: "veya", "ya da" ya da "/" ile ayrılmış seçeneklerin her birini ayrı kalem olarak yaz ve aynı öğün içinde aynı secenek numarasını ver (ilk seçenek grubu 1, ikincisi 2). Seçeneği olmayan kalemde 0.
        8. besin: kalemi aşağıdaki besin listesinden en uygun olanla eşleştir ve adını listede yazdığı gibi yaz. Tam karşılığı yoksa en yakınını seç (ör. "kepekli ekmek" için tam buğday ekmeği). Birçok besinden yapılmış bir yemeğin asıl besini listede varsa onu yaz ve yemek değerini 1 yap (ör. "mercimek çorbası" → Kırmızı mercimek, "bulgur pilavı" → Bulgur, "nohut yemeği" → Nohut, "kuru fasulye" yemeği → Kuru fasulye, "tavuk sote" → Tavuk göğsü). Asıl besini belli olmayan yemeklerde (ör. "sebze yemeği", "türlü") ve listede benzeri olmayan besinlerde besin null. Yemek olmayan kalemlerde yemek 0.
        9. miktar ve birim: listede yazan sayı ve ölçü. "1 su bardağı" → 1 ve "su bardağı"; "100 g" → 100 ve "g"; "yarım ekmek" → 0.5 ve "adet"; "2 yumurta" → 2 ve "adet". Sayı yoksa miktar null, ölçü yoksa birim null. Sayıları JSON sayısı olarak yaz (1.5).
        10. gram: listede gram ya da ml yazıyorsa o sayı; yazmıyorsa bu miktarın yaklaşık yenilebilir gramı (1 su bardağı süt ≈ 200, 1 orta elma ≈ 150, 1 ince dilim ekmek ≈ 25, 1 kibrit kutusu peynir ≈ 30, 1 yemek kaşığı zeytinyağı ≈ 10, 1 kase yoğurt ≈ 200, 10 adet badem ≈ 12, 5 adet zeytin ≈ 20). Miktar "bol", "serbest" ya da "istediğin kadar" gibi belirsizse sebze ve yeşilliklerde 100 yaz. Yemeklerde (yemek 1) gram yemeğin ağırlığı değil, porsiyondaki asıl besinin çiğ ya da kuru gramıdır (1 kase mercimek çorbası ≈ 40, 4 yemek kaşığı bulgur ya da pirinç pilavı ≈ 35, 1 porsiyon nohut ya da kuru fasulye yemeği ≈ 60, 1 porsiyon tavuk sote ≈ 120). Gramı her kalem için doldur; yalnızca hiç tahmin edilemiyorsa null bırak.
        11. Su, şekersiz çay ve kahve gibi kalorisiz içecekleri; egzersiz ve genel önerileri ("bol su için", "tuzu azaltın") kalem olarak yazma.
        12. Ad, telefon, adres gibi kişisel bilgileri hiçbir alana yazma.

        Besin listesi (noktalı virgülle ayrılmış): {{{string.Join("; ", besinAdlari)}}}
        """;

    /// <summary>
    /// Gemini'nin JSON yanıtını liste kalemlerine çevirir: besin adlarını veritabanındaki besinlerle eşleştirir,
    /// gramı ev ölçülerinden hesaplar. JSON bozuksa ListeMi false döner.
    /// </summary>
    public static OkunanListe Coz(string metin, IReadOnlyList<OkumaBesini> besinler)
    {
        var bos = new OkunanListe(false, null, null, [], []);
        JsonDocument belge;
        var temiz = KodBloguTemizle(metin);
        try
        {
            belge = JsonDocument.Parse(temiz);
        }
        catch (JsonException)
        {
            // Model iç içe dizilerde bazen bir parantezi unutuyor ("...,200,0]}}" yerine "...,200,0]]}}").
            try
            {
                belge = JsonDocument.Parse(ParantezleriTamamla(temiz));
            }
            catch (JsonException)
            {
                return bos;
            }
        }

        using (belge)
        {
            var kok = belge.RootElement;
            if (kok.ValueKind != JsonValueKind.Object
                || (kok.TryGetProperty("listeMi", out var listeMi) && listeMi.ValueKind == JsonValueKind.False)
                || HamKalemler(kok) is not { } hamKalemler)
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
            foreach (var oge in hamKalemler)
            {
                if (kalemler.Count >= EnFazlaKalem)
                {
                    break;
                }

                var ogun = OgunBul(oge.Ogun) ?? oncekiOgun;
                oncekiOgun = ogun;

                var besin = BesinBul(oge.Besin, adla, besinler);
                var miktar = oge.Miktar is decimal m && m is > 0 and <= 10_000 ? Math.Round(m, 2) : (decimal?)null;
                var birim = Kisalt(oge.Birim, 30);
                var tahmin = oge.Gram is decimal g && g is >= 1 and <= 5_000 ? Math.Round(g, 1) : (decimal?)null;
                decimal? gram;
                var yemek = besin is not null && oge.Yemek;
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

                var hamMetin = Kisalt(oge.Metin, 200) ?? HamMetinYap(miktar, birim, besin?.Ad);
                if (string.IsNullOrWhiteSpace(hamMetin))
                {
                    continue;
                }

                var secenek = oge.Secenek is decimal s && s is >= 0 and <= 20 ? (byte)s : (byte)0;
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

    /// <summary>Modelin yazdığı bir kalem; iki biçimden de (öğün öğün dizi ya da eski nesne listesi) bu hâle gelir.</summary>
    private sealed record HamKalem(
        string? Ogun, string? Metin, string? Besin, bool Yemek, decimal? Miktar, string? Birim, decimal? Gram,
        decimal? Secenek);

    /// <summary>
    /// Kalemleri okur. Beklenen: {"ogunler": {"kahvalti": [[metin, besin, yemek, miktar, birim, gram, secenek]]}}.
    /// Modeller bazen biraz farklı yazıyor; bunlar da okunur: "ogunler" dizi ({"ogun": "kahvalti", "kalemler": [...]}
    /// ya da {"kahvalti": [...]}), kalem nesne ({"metin": ..., "besin": ...}), 7'şerli düz dizi ve eski biçim
    /// {"kalemler": [{"ogun": ..., "metin": ...}]}. Hiçbiri yoksa null.
    /// </summary>
    private static List<HamKalem>? HamKalemler(JsonElement kok)
    {
        var liste = new List<HamKalem>();
        var bulundu = false;
        if (kok.TryGetProperty("ogunler", out var ogunler))
        {
            bulundu = true;
            if (ogunler.ValueKind == JsonValueKind.Object)
            {
                foreach (var ogun in ogunler.EnumerateObject())
                {
                    KalemleriEkle(liste, ogun.Name, ogun.Value);
                }
            }
            else if (ogunler.ValueKind == JsonValueKind.Array)
            {
                foreach (var oge in ogunler.EnumerateArray())
                {
                    if (oge.ValueKind != JsonValueKind.Object)
                    {
                        continue;
                    }

                    var ad = Metin(oge, "ogun") ?? Metin(oge, "ad");
                    foreach (var alan in oge.EnumerateObject())
                    {
                        KalemleriEkle(liste, ad ?? alan.Name, alan.Value);
                    }
                }
            }
        }

        if (kok.TryGetProperty("kalemler", out var dizi) && dizi.ValueKind == JsonValueKind.Array)
        {
            bulundu = true;
            KalemleriEkle(liste, null, dizi);
        }

        return bulundu ? liste : null;
    }

    private const int KalemDegerSayisi = 7;

    /// <summary>Bir öğünün kalemlerini ekler: dizi dizisi, nesne dizisi ya da 7'şerli düz dizi.</summary>
    private static void KalemleriEkle(List<HamKalem> liste, string? ogun, JsonElement kalemler)
    {
        if (kalemler.ValueKind == JsonValueKind.Object)
        {
            // {"kahvalti": {"kalemler": [...]}}
            foreach (var alan in kalemler.EnumerateObject())
            {
                if (alan.Value.ValueKind == JsonValueKind.Array)
                {
                    KalemleriEkle(liste, ogun, alan.Value);
                }
            }

            return;
        }

        if (kalemler.ValueKind != JsonValueKind.Array)
        {
            return;
        }

        var ogeler = kalemler.EnumerateArray().ToList();
        // Düz dizi: ["1 su bardağı süt", "Süt (yarım yağlı)", 0, 1, "su bardağı", 200, 0, "2 yumurta", ...]
        if (ogeler.Count >= KalemDegerSayisi && ogeler.Count % KalemDegerSayisi == 0
            && ogeler.All(o => o.ValueKind is not (JsonValueKind.Array or JsonValueKind.Object))
            && ogeler[0].ValueKind == JsonValueKind.String)
        {
            for (var i = 0; i < ogeler.Count; i += KalemDegerSayisi)
            {
                liste.Add(DiziKalemi(ogun, ogeler.GetRange(i, KalemDegerSayisi)));
            }

            return;
        }

        foreach (var d in ogeler)
        {
            if (d.ValueKind == JsonValueKind.Array)
            {
                liste.Add(DiziKalemi(ogun, d.EnumerateArray().ToList()));
            }
            else if (d.ValueKind == JsonValueKind.Object)
            {
                liste.Add(new HamKalem(Metin(d, "ogun") ?? ogun, Metin(d, "metin"), Metin(d, "besin"),
                    d.TryGetProperty("yemek", out var y) && Dogru(y), Sayi(d, "miktar"), Metin(d, "birim"),
                    Sayi(d, "gram"), Sayi(d, "secenek")));
            }
        }
    }

    /// <summary>[metin, besin, yemek, miktar, birim, gram, secenek] sıralı dizisinden kalem.</summary>
    private static HamKalem DiziKalemi(string? ogun, List<JsonElement> d)
    {
        JsonElement? Al(int i) => i < d.Count ? d[i] : null;
        return new HamKalem(ogun, MetinDegeri(Al(0)), MetinDegeri(Al(1)), Dogru(Al(2)), SayiDegeri(Al(3)),
            MetinDegeri(Al(4)), SayiDegeri(Al(5)), SayiDegeri(Al(6)));
    }

    private static string? MetinDegeri(JsonElement? deger) =>
        deger is { ValueKind: JsonValueKind.String } d ? d.GetString()?.Trim() : null;

    /// <summary>true ya da 1 (yemek alanı).</summary>
    private static bool Dogru(JsonElement? deger) =>
        deger is { } d && (d.ValueKind == JsonValueKind.True
                           || (d.ValueKind == JsonValueKind.Number && d.TryGetDecimal(out var n) && n == 1));

    private static string? Metin(JsonElement oge, string ad) =>
        oge.TryGetProperty(ad, out var deger) ? MetinDegeri(deger) : null;

    private static decimal? Sayi(JsonElement oge, string ad) =>
        oge.TryGetProperty(ad, out var deger) ? SayiDegeri(deger) : null;

    /// <summary>Sayı ya da "1,5" gibi metin olarak gelmiş sayı.</summary>
    private static decimal? SayiDegeri(JsonElement? kutu)
    {
        if (kutu is not { } deger)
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

    /// <summary>
    /// Eksik kapanış parantezlerini tamamlar: yanlış yerde kapanan bir "}" ya da "]" görülünce önce açık kalanları
    /// kapatır, metnin sonunda da açık kalan her şeyi kapatır. Fazla kapanışlar atılır. Metinlerin (tırnak içi)
    /// içine dokunmaz. Yalnızca JSON okunamadığında kullanılır.
    /// </summary>
    public static string ParantezleriTamamla(string json)
    {
        var sonuc = new System.Text.StringBuilder(json.Length + 8);
        var acik = new Stack<char>();
        var metinde = false;
        var kacis = false;
        foreach (var c in json)
        {
            if (metinde)
            {
                sonuc.Append(c);
                if (kacis)
                {
                    kacis = false;
                }
                else if (c == '\\')
                {
                    kacis = true;
                }
                else if (c == '"')
                {
                    metinde = false;
                }

                continue;
            }

            switch (c)
            {
                case '"':
                    metinde = true;
                    sonuc.Append(c);
                    break;
                case '{' or '[':
                    acik.Push(c);
                    sonuc.Append(c);
                    break;
                case '}' or ']':
                    var acan = c == '}' ? '{' : '[';
                    if (!acik.Contains(acan))
                    {
                        break; // Eşi olmayan fazla kapanış.
                    }

                    while (acik.Peek() != acan)
                    {
                        sonuc.Append(acik.Pop() == '{' ? '}' : ']');
                    }

                    acik.Pop();
                    sonuc.Append(c);
                    break;
                default:
                    sonuc.Append(c);
                    break;
            }
        }

        while (acik.Count > 0)
        {
            sonuc.Append(acik.Pop() == '{' ? '}' : ']');
        }

        return sonuc.ToString();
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
