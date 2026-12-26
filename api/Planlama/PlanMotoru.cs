// [PLAN MOTORU] Diyet listesini kullanıcının bütçesine, alerjilerine ve sevmediği besinlere göre gün gün plana çevirir.
// Veritabanına dokunmaz: girdiyi alır, planı döner. Böylece tek başına denenebilir (PlanController kullanır).
using System.Globalization;

namespace DiyetButcemApi.Planlama;

/// <summary>PlanKalemi.DegisimNedeni değerleri (veritabanındaki CHECK kuralıyla aynı).</summary>
public static class DegisimNedeni
{
    public const string Butce = "Butce";
    public const string Alerji = "Alerji";
    public const string Sevmiyor = "Sevmiyor";

    /// <summary>Kullanıcı planda kendisi değiştirdi (Planım'da besine dokunup).</summary>
    public const string Kullanici = "Kullanici";
}

/// <summary>Öğünlerin veritabanındaki adları, günün içindeki sırasıyla.</summary>
public static class Ogunler
{
    public static readonly IReadOnlyList<string> Hepsi = ["kahvalti", "ara1", "ogle", "ara2", "aksam", "gece"];

    public static int Sirasi(string ogun)
    {
        for (var i = 0; i < Hepsi.Count; i++)
        {
            if (Hepsi[i] == ogun)
            {
                return i;
            }
        }

        return Hepsi.Count;
    }
}

/// <summary>Plan için gereken besin bilgisi. Değerler 100 g içindir; Fiyat100 bilinmiyorsa null.</summary>
public sealed record PlanBesini(
    int BesinId,
    string Ad,
    int GrupId,
    decimal Kcal100,
    decimal Protein100,
    decimal Yag100,
    decimal Karb100,
    bool KetoUygun,
    bool Vejetaryen,
    bool Vegan,
    decimal? Fiyat100,
    IReadOnlyCollection<int> Alerjenler);

/// <summary>Diyetisyenin listesindeki bir kalem. Aynı öğünde aynı SecenekNo (0 değilse) "veya"lı seçeneklerdir.</summary>
public sealed record PlanListeKalemi(
    int ListeKalemiId,
    string Ogun,
    string HamMetin,
    int? BesinId,
    decimal? Gram,
    byte SecenekNo,
    short Sira);

/// <summary>
/// Planın girdisi. Butce, planın bütün günleri içindir. Sevmedikler esnek tercihtir (mümkünse değiştirilir);
/// Kesinler ve alerjenleri içeren besinler hiçbir planda yer almaz. DiyetTuru: "Ketojenik", "Vejetaryen", "Vegan"
/// ya da null.
/// </summary>
public sealed record PlanIstegi(
    IReadOnlyList<PlanListeKalemi> Kalemler,
    string? DiyetTuru,
    int GunSayisi,
    decimal Butce,
    IReadOnlyCollection<int> Alerjenler,
    IReadOnlyCollection<int> Sevmedikler,
    IReadOnlyCollection<int> Kesinler);

/// <summary>Planın bir kalemi. DegisimNedeni null ise besin listedekinin aynısıdır.</summary>
public sealed record UretilenKalem(
    short GunNo,
    string Ogun,
    int BesinId,
    decimal Gram,
    decimal Maliyet,
    int ListeKalemiId,
    string? DegisimNedeni,
    short Sira);

public sealed record PlanSonucu(IReadOnlyList<UretilenKalem> Kalemler, decimal TahminiMaliyet, IReadOnlyList<string> Uyarilar);

/// <summary>
/// Plandaki bir kalemin yerine konabilecek besinleri bulmak için girdi. AsilBesinId listedeki besindir (diyetisyenin
/// yazdığı), AsilGram onun listedeki miktarı; SimdikiBesinId plandaki besindir (değişmişse asıldan farklı).
/// ListeBesinleri, listenin diyet türünü (bütün besinleri vegan mı gibi) anlamak için listedeki bütün besinlerdir.
/// </summary>
public sealed record SecenekIstegi(
    int AsilBesinId,
    decimal AsilGram,
    int SimdikiBesinId,
    string? DiyetTuru,
    IReadOnlyCollection<int> ListeBesinleri,
    IReadOnlyCollection<int> Alerjenler,
    IReadOnlyCollection<int> Sevmedikler,
    IReadOnlyCollection<int> Kesinler);

/// <summary>
/// Kalemin yerine konabilecek bir besin. Gram, listedeki besinle aynı kaloriyi verecek miktardır. Maliyet fiyatı
/// bilinmiyorsa null. ListedekiBesin: diyetisyenin yazdığı besin (plan onu değiştirmişti). AyniTur: listedeki besinle
/// aynı alt türden (mercimek yerine nohut, somon yerine hamsi).
/// </summary>
public sealed record KalemSecenegi(int BesinId, decimal Gram, decimal? Maliyet, bool ListedekiBesin, bool AyniTur);

public static class PlanMotoru
{
    // Yerine gelen besinin miktarı, kalorisi aynı kalacak şekilde hesaplanır; aslının yarısından az ya da iki
    // katından çok olamaz (100 g salatalık yerine 3 g zeytinyağı gibi saçma değişimler olmasın).
    private const decimal EnAzOran = 0.5m;
    private const decimal EnCokOran = 2m;

    // Enerjinin proteinden, yağdan ve karbonhidrattan gelen payları arasındaki fark (0: aynı, 1: tamamen farklı).
    // Alerji ve sevmeme zorunlu bir değişim olduğu için biraz daha geniş tutulur.
    private const double AlerjiIcinEnCokFark = 0.35;
    private const double ButceIcinEnCokFark = 0.25;

    // Değişimde porsiyonun proteini en fazla bu kadar sapabilir: %35 ya da 2 g'dan büyüğü. Alerji ve sevmemede biraz
    // daha geniş (%40 ya da 3 g): 30 g beyaz peynir yerine 25 g kaşar (2,3 g fark) gelebilsin.
    private const decimal ProteinPayi = 0.35m;
    private const decimal EnAzProteinPayi = 2m;
    private const decimal AlerjiIcinProteinPayi = 0.40m;
    private const decimal AlerjiIcinEnAzProteinPayi = 3m;

    // Aynı gruptaki besinlerin birbirinin yerine geçebilen kümeleri (sadeleştirilmiş ad parçalarıyla). Bütçe için
    // değişim yalnızca aynı alt türde yapılır: somon yerine hamsi olur, ceviz yerine tahin ya da tavuk yerine kıyma
    // olmaz. Sıra önemlidir: ilk eşleşen alt tür alınır ("domates salçası" çeşnidir, "yulaf ezmesi" tahıldır).
    private static readonly (string Tur, string[] Parcalar)[] AltTurler =
    [
        ("yag", ["zeytinyagi", "aycicek yagi", "tereyagi", "misirozu yagi", "findik yagi"]),
        ("cesni", ["kuru sogan", "sarimsak", "salca"]),
        ("salata", ["domates", "salatalik", "marul", "kivircik", "roka", "maydanoz", "dereotu", "taze sogan", "biber",
            "turp", "semizotu", "nane"]),
        ("pisirme", ["brokoli", "karnabahar", "ispanak", "kabak", "patlican", "pirasa", "taze fasulye", "bezelye",
            "lahana", "mantar", "kereviz", "pancar", "enginar", "bamya", "havuc"]),
        ("zeytin", ["zeytin"]),
        ("avokado", ["avokado"]),
        ("tahil", ["yulaf ezmesi", "bulgur", "pirinc", "makarna", "kuskus", "karabugday", "kinoa", "sehriye"]),
        ("ekmek", ["ekmek", "ekmegi", "simit", "lavas", "bazlama", "galeta"]),
        ("patates", ["patates"]),
        ("ezme", ["tahin", "fistik ezmesi"]),
        ("tohum", ["tohumu", "cekirdegi", "susam"]),
        ("kuruyemis", ["ceviz", "badem", "findik", "fistigi", "kaju"]),
        ("balik", ["somon", "levrek", "cipura", "hamsi", "uskumru", "ton baligi", "palamut", "sardalya", "alabalik"]),
        ("deniz urunu", ["karides", "kalamar", "midye"]),
        ("kanatli", ["tavuk", "hindi"]),
        ("kirmizi et", ["dana", "kuzu", "kiyma", "kusbasi", "biftek"]),
        ("yumurta", ["yumurta"]),
        ("kuru meyve", ["kuru kayisi", "kuru uzum", "kuru incir", "kuru erik", "hurma"]),
        ("yogurt", ["yogurt"]),
        ("sut", ["sut", "kefir", "ayran"]),
    ];

    // Bütçe için hiç değiştirilmeyen alt türler: yağın türü (çiğ zeytinyağı yerine ayçiçek yağı olmaz), salata
    // sebzeleri ve çeşniler öğünün kendisidir; zaten ucuzdur, değişince kazanç birkaç lirayı geçmez.
    private static readonly HashSet<string> ButcedeKorunanlar = ["yag", "cesni", "salata", "avokado", "yumurta"];

    // Tam tahıl: lifli tahıl yalnızca yine lifli tahılla değişir (tam buğday ekmeği yerine beyaz ekmek olmaz).
    private static readonly string[] TamTahilParcalari =
        ["tam bugday", "tam tahil", "kepekli", "cavdar", "yulaf", "esmer", "bulgur", "karabugday", "kinoa"];

    // Bütçe değişimi en az bu kadar kazandırmalı: planın ilk maliyetinin %1'i, en az 5 TL. Birkaç liralık kazanç için
    // diyetisyenin seçtiği besin değişmez.
    private const decimal EnAzTasarrufPayi = 0.01m;
    private const decimal EnAzTasarruf = 5m;

    // Ad benzerliğine bakılırken atlanan sözcükler ("Beyaz ekmek" ile "Beyaz peynir" aynı tür değildir).
    private static readonly HashSet<string> TurDisiSozcukler =
    [
        "tam", "yagli", "az", "yarim", "kemiksiz", "konserve", "kuru", "taze", "yesil", "kirmizi", "beyaz", "siyah",
        "tatli", "bugday", "buyuk", "kucuk", "orta", "kapya", "esmer"
    ];

    public static PlanSonucu Olustur(PlanIstegi istek, IReadOnlyDictionary<int, PlanBesini> besinler)
    {
        if (istek.GunSayisi is < 1 or > 30)
        {
            throw new ArgumentOutOfRangeException(nameof(istek), "Gün sayısı 1 ile 30 arasında olmalı.");
        }

        var motor = new Calisma(istek, besinler);
        return motor.Calis();
    }

    /// <summary>
    /// Plandaki bir kalemin yerine konabilecek besinler, en uygunu önce. Kurallar alerji ve sevmeme değişimindekiyle
    /// aynıdır: aynı grup, alerjen ve kesin kaçınılan besin yok, sevilmeyen yok, diyetin türüne uygun, kalori dağılımı
    /// ve proteini yakın; sıralama önce aynı alt tür, tam tahılın yerine yine tam tahıl, sonra besin değerleri en yakın.
    /// Plandaki besin listedekinden farklıysa ve listedeki yasak değilse ilk seçenek listedeki besindir.
    /// Plandaki besinin kendisi seçeneklerde yoktur.
    /// </summary>
    public static IReadOnlyList<KalemSecenegi> Secenekler(SecenekIstegi istek, IReadOnlyDictionary<int, PlanBesini> besinler,
        int enFazla = 6)
    {
        if (!besinler.ContainsKey(istek.AsilBesinId) || istek.AsilGram <= 0)
        {
            return [];
        }

        var motor = new Calisma(
            new PlanIstegi([], istek.DiyetTuru, 1, 0m, istek.Alerjenler, istek.Sevmedikler, istek.Kesinler), besinler);
        return motor.Secenekler(istek, enFazla);
    }

    /// <summary>Tutarı Türkçe yazar: 1234.5 → "1.234,50 ₺". Sunucunun dil ayarına bağlı değildir.</summary>
    public static string Tl(decimal tutar)
    {
        var metin = Math.Round(tutar, 2, MidpointRounding.AwayFromZero).ToString("N2", CultureInfo.InvariantCulture);
        return metin.Replace(',', '#').Replace('.', ',').Replace('#', '.') + " ₺";
    }

    /// <summary>Bir planın tek çalışması. Ara sonuçlar alanlarda tutulur.</summary>
    private sealed class Calisma(PlanIstegi istek, IReadOnlyDictionary<int, PlanBesini> besinler)
    {
        private readonly HashSet<int> _alerjenler = [.. istek.Alerjenler];
        private readonly HashSet<int> _sevmedikler = [.. istek.Sevmedikler];
        private readonly HashSet<int> _kesinler = [.. istek.Kesinler];
        private readonly List<string> _uyarilar = [];

        // Listedeki asıl besin → plandaki besin (null: plandan çıkarıldı) ve değişim nedeni.
        private readonly Dictionary<int, (int? BesinId, string? Neden)> _cozum = [];

        // Asıl besinin listedeki en büyük porsiyonu (g): değişimde protein farkı buna göre ölçülür.
        private readonly Dictionary<int, decimal> _porsiyon = [];

        // Değişimlerin korunacak diyet özellikleri: listenin türü ya da bütün besinleri öyleyse.
        private bool _vegan;
        private bool _vejetaryen;
        private bool _keto;

        public PlanSonucu Calis()
        {
            var yuvalar = YuvalariKur();
            var olaylar = new List<Olay>();
            for (var gun = 1; gun <= istek.GunSayisi; gun++)
            {
                for (var y = 0; y < yuvalar.Count; y++)
                {
                    // "Veya"lı seçenekler günlere sırayla dağıtılır: 1. gün ilki, 2. gün ikincisi...
                    var secenekler = yuvalar[y];
                    olaylar.Add(new Olay((short)gun, (short)y, secenekler[(gun - 1) % secenekler.Count]));
                }
            }

            foreach (var asilId in olaylar.Select(o => o.Kalem.BesinId!.Value).Distinct())
            {
                Coz(besinler[asilId]);
            }

            ButceyeSigdir(olaylar);
            return Sonuc(olaylar);
        }

        /// <summary>
        /// Listedeki kalemleri öğün sırasıyla "yuva"lara ayırır. Seçeneksiz her kalem bir yuvadır; aynı öğünde aynı
        /// SecenekNo'yu taşıyan kalemler tek yuvadır ve plan her gün bunlardan birini seçer.
        /// </summary>
        private List<List<PlanListeKalemi>> YuvalariKur()
        {
            var gecerli = new List<PlanListeKalemi>();
            var eslesmeyen = new List<string>();
            foreach (var kalem in istek.Kalemler.OrderBy(k => Ogunler.Sirasi(k.Ogun)).ThenBy(k => k.Sira))
            {
                if (kalem.BesinId is int id && besinler.ContainsKey(id) && kalem.Gram is > 0)
                {
                    gecerli.Add(kalem);
                }
                else
                {
                    eslesmeyen.Add(kalem.HamMetin);
                }
            }

            if (eslesmeyen.Count > 0)
            {
                _uyarilar.Add($"Listedeki {eslesmeyen.Count} satır bir besinle eşleşmediği ya da miktarı olmadığı için " +
                              $"plana alınmadı: {Ornekler(eslesmeyen)}. Listeyi düzenleyip ekleyebilirsin.");
            }

            foreach (var kalem in gecerli)
            {
                var id = kalem.BesinId!.Value;
                _porsiyon[id] = Math.Max(_porsiyon.GetValueOrDefault(id), kalem.Gram!.Value);
            }

            DiyetiBelirle(gecerli.Select(B).ToList());

            var yuvalar = new List<List<PlanListeKalemi>>();
            foreach (var ogunGrubu in gecerli.GroupBy(k => k.Ogun))
            {
                var secenekGruplari = new Dictionary<byte, List<PlanListeKalemi>>();
                foreach (var kalem in ogunGrubu)
                {
                    if (kalem.SecenekNo == 0)
                    {
                        yuvalar.Add([kalem]);
                    }
                    else if (secenekGruplari.TryGetValue(kalem.SecenekNo, out var grup))
                    {
                        grup.Add(kalem);
                    }
                    else
                    {
                        var yeni = new List<PlanListeKalemi> { kalem };
                        secenekGruplari[kalem.SecenekNo] = yeni;
                        yuvalar.Add(yeni);
                    }
                }
            }

            // Öğün sırası, sonra her yuvanın listedeki ilk kaleminin sırası.
            yuvalar = [.. yuvalar
                .OrderBy(y => Ogunler.Sirasi(y[0].Ogun))
                .ThenBy(y => y.Min(k => k.Sira))];

            // Seçeneklerden yasak (alerji, kesin) ya da sevilmeyen olanlar, uygun seçenek kaldıkça kullanılmaz.
            // Hepsi uygunsuzsa hepsi kalır: değiştirme ya da çıkarma Coz'da yapılır.
            for (var i = 0; i < yuvalar.Count; i++)
            {
                var yuva = yuvalar[i];
                if (yuva.Count == 1)
                {
                    continue;
                }

                var temiz = yuva.Where(k => !Yasak(B(k)) && !_sevmedikler.Contains(k.BesinId!.Value)).ToList();
                var yasaksiz = yuva.Where(k => !Yasak(B(k))).ToList();
                yuvalar[i] = temiz.Count > 0 ? temiz : yasaksiz.Count > 0 ? yasaksiz : yuva;
            }

            return yuvalar;
        }

        /// <summary>
        /// Liste vegan ya da vejetaryen türdeyse (ya da bütün besinleri öyleyse) değişimler de öyle olur; ketojenik
        /// listede yalnızca ketoya uygun besin önerilir.
        /// </summary>
        private void DiyetiBelirle(IReadOnlyList<PlanBesini> listeBesinleri)
        {
            _vegan = istek.DiyetTuru == "Vegan" || (listeBesinleri.Count > 0 && listeBesinleri.All(b => b.Vegan));
            _vejetaryen = _vegan || istek.DiyetTuru == "Vejetaryen"
                || (listeBesinleri.Count > 0 && listeBesinleri.All(b => b.Vejetaryen));
            _keto = istek.DiyetTuru == "Ketojenik";
        }

        /// <summary>Plandaki kalemin yerine konabilecek besinler (PlanMotoru.Secenekler).</summary>
        public IReadOnlyList<KalemSecenegi> Secenekler(SecenekIstegi s, int enFazla)
        {
            var asil = besinler[s.AsilBesinId];
            _porsiyon[asil.BesinId] = s.AsilGram;
            DiyetiBelirle(s.ListeBesinleri.Where(besinler.ContainsKey).Select(id => besinler[id]).ToList());

            var tur = AltTur(asil);
            var sonuc = new List<KalemSecenegi>();
            if (s.SimdikiBesinId != asil.BesinId && !Yasak(asil))
            {
                sonuc.Add(Secenek(asil, asil, s.AsilGram, tur, listedeki: true));
            }

            foreach (var aday in SiraliYedekler(asil))
            {
                if (sonuc.Count >= enFazla)
                {
                    break;
                }

                if (aday.BesinId != s.SimdikiBesinId)
                {
                    sonuc.Add(Secenek(asil, aday, s.AsilGram, tur, listedeki: false));
                }
            }

            return sonuc.Count > enFazla ? sonuc.GetRange(0, Math.Max(0, enFazla)) : sonuc;
        }

        private static KalemSecenegi Secenek(PlanBesini asil, PlanBesini besin, decimal asilGram, string? tur, bool listedeki)
        {
            var gram = Gram(asil, besin, asilGram);
            decimal? maliyet = besin.Fiyat100 is decimal fiyat
                ? Math.Round(gram * fiyat / 100m, 2, MidpointRounding.AwayFromZero)
                : null;
            return new KalemSecenegi(besin.BesinId, gram, maliyet, listedeki,
                listedeki || (tur is not null && AltTur(besin) == tur));
        }

        /// <summary>Asıl besinin planda neyle yer alacağına karar verir.</summary>
        private void Coz(PlanBesini asil)
        {
            if (Alerjik(asil))
            {
                var yedek = EnYakinYedek(asil);
                _cozum[asil.BesinId] = (yedek?.BesinId, DegisimNedeni.Alerji);
                if (yedek is null)
                {
                    _uyarilar.Add($"{asil.Ad} alerjin nedeniyle plandan çıkarıldı; yerine uygun bir besin bulunamadı.");
                }
            }
            else if (_kesinler.Contains(asil.BesinId))
            {
                var yedek = EnYakinYedek(asil);
                _cozum[asil.BesinId] = (yedek?.BesinId, DegisimNedeni.Sevmiyor);
                if (yedek is null)
                {
                    _uyarilar.Add($"{asil.Ad} kesin kaçındığın besinlerde; yerine uygun bir besin bulunamadığı için " +
                                  "plandan çıkarıldı.");
                }
            }
            else if (_sevmedikler.Contains(asil.BesinId))
            {
                var yedek = EnYakinYedek(asil);
                if (yedek is null)
                {
                    _cozum[asil.BesinId] = (asil.BesinId, null);
                    _uyarilar.Add($"{asil.Ad} sevmediğin besinlerde ama yerine uygun bir besin bulunamadı; planda kaldı.");
                }
                else
                {
                    _cozum[asil.BesinId] = (yedek.BesinId, DegisimNedeni.Sevmiyor);
                }
            }
            else
            {
                _cozum[asil.BesinId] = (asil.BesinId, null);
            }
        }

        /// <summary>
        /// Plan bütçeyi aşıyorsa en çok tasarruf sağlayan besinden başlayarak, bütçeye inene kadar besinleri aynı
        /// gruptan, kalori ve protein olarak yakın, daha ucuz besinlerle değiştirir. Miktarlar azaltılmaz: kalori
        /// aynı kalır. Önce aynı türden besin (ekmek yerine ekmek), sonra planda olmayan besin (her şey aynı besine
        /// dönmesin), sonra en ucuzu seçilir.
        /// </summary>
        private void ButceyeSigdir(List<Olay> olaylar)
        {
            var toplam = olaylar.Sum(Maliyet);
            if (toplam <= istek.Butce)
            {
                return;
            }

            var asilGramlari = olaylar
                .GroupBy(o => o.Kalem.BesinId!.Value)
                .ToDictionary(g => g.Key, g => g.Sum(o => o.Kalem.Gram!.Value));
            var plandakiler = _cozum.Values.Where(c => c.BesinId is not null).Select(c => c.BesinId!.Value).ToHashSet();
            var degisenler = new HashSet<int>();
            var enAzTasarruf = Math.Max(EnAzTasarruf, toplam * EnAzTasarrufPayi);

            while (toplam > istek.Butce)
            {
                (int AsilId, PlanBesini Yeni, decimal Tasarruf)? enIyi = null;
                foreach (var (asilId, asilGram) in asilGramlari)
                {
                    if (degisenler.Contains(asilId) || _cozum[asilId].BesinId is not int simdikiId
                        || AsilYuzGramFiyati(besinler[asilId], besinler[simdikiId]) is not decimal simdikiFiyat)
                    {
                        continue;
                    }

                    var asil = besinler[asilId];
                    var simdiki = besinler[simdikiId];
                    if (AltTur(asil) is string korunan && ButcedeKorunanlar.Contains(korunan))
                    {
                        continue;
                    }

                    var secilen = Adaylar(asil, ButceIcinEnCokFark, ProteinPayi, EnAzProteinPayi)
                        .Where(a => a.BesinId != simdikiId && ButceIcinUygun(asil, a))
                        .Select(a => (Besin: a, Fiyat: AsilYuzGramFiyati(asil, a)))
                        .Where(a => a.Fiyat < simdikiFiyat)
                        .OrderBy(a => AyniTur(simdiki, a.Besin) || AyniTur(asil, a.Besin) ? 0 : 1)
                        .ThenBy(a => plandakiler.Contains(a.Besin.BesinId) ? 1 : 0)
                        .ThenBy(a => a.Fiyat)
                        .FirstOrDefault();
                    if (secilen.Besin is null)
                    {
                        continue;
                    }

                    var tasarruf = asilGram * (simdikiFiyat - secilen.Fiyat!.Value) / 100m;
                    if (tasarruf < enAzTasarruf)
                    {
                        continue;
                    }

                    if (enIyi is null || tasarruf > enIyi.Value.Tasarruf)
                    {
                        enIyi = (asilId, secilen.Besin, tasarruf);
                    }
                }

                if (enIyi is not { } secim)
                {
                    break;
                }

                // Alerji ya da sevmeme yüzünden zaten değişmişse ilk neden kalır.
                _cozum[secim.AsilId] = (secim.Yeni.BesinId, _cozum[secim.AsilId].Neden ?? DegisimNedeni.Butce);
                degisenler.Add(secim.AsilId);
                plandakiler.Add(secim.Yeni.BesinId);
                toplam = olaylar.Sum(Maliyet);
            }

            if (toplam > istek.Butce)
            {
                _uyarilar.Add($"Bütçen bu listeye yetmiyor: en uygun hâliyle tahmini maliyet {Tl(toplam)}, bütçen " +
                              $"{Tl(istek.Butce)}. Listedeki besinlerin yerine konabilecek daha ucuz ve uygun besin kalmadı.");
            }
        }

        private PlanSonucu Sonuc(List<Olay> olaylar)
        {
            var kalemler = new List<UretilenKalem>();
            var fiyatsiz = new List<string>();
            foreach (var olay in olaylar)
            {
                var asil = B(olay.Kalem);
                var (besinId, neden) = _cozum[asil.BesinId];
                if (besinId is not int id)
                {
                    continue;
                }

                var besin = besinler[id];
                var gram = Gram(asil, besin, olay.Kalem.Gram!.Value);
                var maliyet = besin.Fiyat100 is decimal fiyat
                    ? Math.Round(gram * fiyat / 100m, 2, MidpointRounding.AwayFromZero)
                    : 0m;
                if (besin.Fiyat100 is null && !fiyatsiz.Contains(besin.Ad))
                {
                    fiyatsiz.Add(besin.Ad);
                }

                kalemler.Add(new UretilenKalem(olay.GunNo, olay.Kalem.Ogun, id, gram, maliyet, olay.Kalem.ListeKalemiId,
                    neden, olay.Yuva));
            }

            if (fiyatsiz.Count > 0)
            {
                _uyarilar.Add($"Fiyatı bilinmeyen {fiyatsiz.Count} besin maliyete katılmadı: {Ornekler(fiyatsiz)}.");
            }

            return new PlanSonucu(kalemler, kalemler.Sum(k => k.Maliyet), _uyarilar);
        }

        /// <summary>
        /// Alerji ya da sevmeme yüzünden değişim. Sırayla: aynı alt türden besin (mercimek yerine nohut, somon yerine
        /// hamsi), tam tahılın yerine yine tam tahıl, aynı besinin başka çeşidi değil (kırmızı yerine yeşil mercimek
        /// ancak başka aday yoksa), sonra besin değerleri en yakın olan.
        /// </summary>
        private PlanBesini? EnYakinYedek(PlanBesini asil) => SiraliYedekler(asil).FirstOrDefault();

        /// <summary>EnYakinYedek'in sırasıyla bütün uygun yedekler (Planım'da elle değiştirmenin seçenekleri).</summary>
        private IEnumerable<PlanBesini> SiraliYedekler(PlanBesini asil)
        {
            var tur = AltTur(asil);
            var tamTahil = TamTahil(asil);
            return Adaylar(asil, AlerjiIcinEnCokFark, AlerjiIcinProteinPayi, AlerjiIcinEnAzProteinPayi)
                .Select(aday =>
                {
                    var oran = (double)KaloriOrani(asil, aday)!.Value;
                    var puan = EnerjiFarki(asil, aday) + 0.3 * Math.Abs(Math.Log(oran));
                    // Fiyatı bilinen besin tercih edilir; eşit puanda ucuz olan.
                    puan += AsilYuzGramFiyati(asil, aday) is decimal fiyat ? (double)fiyat / 10_000 : 0.2;
                    return (Aday: aday,
                        TurFarkli: tur is not null && AltTur(aday) == tur ? 0 : 1,
                        TahilDustu: tamTahil && !TamTahil(aday) ? 1 : 0,
                        Cesit: AyniBesininCesidi(asil, aday) ? 1 : 0,
                        Puan: puan);
                })
                .OrderBy(x => x.TurFarkli)
                .ThenBy(x => x.TahilDustu)
                .ThenBy(x => x.Cesit)
                .ThenBy(x => x.Puan)
                .Select(x => x.Aday);
        }

        /// <summary>Bütçe için değişime uygun mu: aynı alt tür (biliniyorsa) ve tam tahıl yine tam tahılla.</summary>
        private static bool ButceIcinUygun(PlanBesini asil, PlanBesini aday) =>
            (AltTur(asil) is not string tur || AltTur(aday) == tur)
            && (!TamTahil(asil) || TamTahil(aday));

        /// <summary>Besinin alt türü (AltTurler); tanınmıyorsa null ve yalnızca grubuna bakılır.</summary>
        private static string? AltTur(PlanBesini b)
        {
            var ad = Helpers.Arama.Sadelestir(b.Ad);
            foreach (var (tur, parcalar) in AltTurler)
            {
                if (parcalar.Any(ad.Contains))
                {
                    return tur;
                }
            }

            return null;
        }

        private static bool TamTahil(PlanBesini b)
        {
            var ad = Helpers.Arama.Sadelestir(b.Ad);
            return TamTahilParcalari.Any(ad.Contains);
        }

        /// <summary>
        /// Aynı besinin başka çeşidi mi: adlar yalnızca renk, yağ oranı, boy gibi sözcüklerde ayrılıyor ("Kırmızı
        /// mercimek" ile "Yeşil mercimek"). "Beyaz peynir" ile "Kaşar peyniri" farklı besindir.
        /// </summary>
        private static bool AyniBesininCesidi(PlanBesini a, PlanBesini b)
        {
            var aSozcukler = Sozcukler(a.Ad);
            return aSozcukler.Count > 0 && aSozcukler.ToHashSet().SetEquals(Sozcukler(b.Ad));
        }

        /// <summary>Asıl besinin yerine geçebilecek besinler: aynı grup, uygun, benzer kalori dağılımı ve protein.</summary>
        private IEnumerable<PlanBesini> Adaylar(PlanBesini asil, double enCokFark, decimal proteinPayi,
            decimal enAzProteinPayi)
        {
            foreach (var aday in besinler.Values)
            {
                if (aday.BesinId == asil.BesinId || aday.GrupId != asil.GrupId || Yasak(aday)
                    || _sevmedikler.Contains(aday.BesinId) || !DiyeteUygun(asil, aday)
                    || KaloriOrani(asil, aday) is not decimal oran || EnerjiFarki(asil, aday) > enCokFark)
                {
                    continue;
                }

                // Porsiyondaki protein: 15 g ceviz yerine 16 g keten tohumu olur, 150 g tavuk yerine 150 g somon olmaz.
                var porsiyon = _porsiyon.GetValueOrDefault(asil.BesinId, 100m) / 100m;
                var asilProtein = asil.Protein100 * porsiyon;
                var proteinFarki = Math.Abs(asilProtein - aday.Protein100 * oran * porsiyon);
                if (proteinFarki > Math.Max(enAzProteinPayi, asilProtein * proteinPayi))
                {
                    continue;
                }

                yield return aday;
            }
        }

        /// <summary>
        /// Aday listenin diyetine uymalı: vegan listede yalnızca vegan, vejetaryen listede yalnızca vejetaryen,
        /// ketojenik listede yalnızca ketoya uygun besin. Ketoya uygun bir besinin yerine de ketoya uygun gelir.
        /// </summary>
        private bool DiyeteUygun(PlanBesini asil, PlanBesini aday) =>
            (!_vegan || aday.Vegan)
            && (!_vejetaryen || aday.Vejetaryen)
            && (!_keto || aday.KetoUygun)
            && (!_keto || !asil.KetoUygun || aday.KetoUygun);

        /// <summary>Adları aynı türü gösteriyor mu: "Tam buğday ekmeği" ile "Kepekli ekmek", "Siyah zeytin" ile "Yeşil zeytin".</summary>
        private static bool AyniTur(PlanBesini a, PlanBesini b)
        {
            var aSozcukler = Sozcukler(a.Ad);
            foreach (var y in Sozcukler(b.Ad))
            {
                foreach (var x in aSozcukler)
                {
                    if (x == y
                        || (x.Length >= 4 && y.Length >= 4 && (x[..4] == y[..4] || x.Contains(y) || y.Contains(x))))
                    {
                        return true;
                    }
                }
            }

            return false;
        }

        private static List<string> Sozcukler(string ad)
        {
            var sade = new string(Helpers.Arama.Sadelestir(ad).Select(c => char.IsLetter(c) ? c : ' ').ToArray());
            return [.. sade.Split(' ', StringSplitOptions.RemoveEmptyEntries)
                .Where(s => s.Length >= 3 && !TurDisiSozcukler.Contains(s))];
        }

        /// <summary>
        /// 1 g asıl besinin kalorisini karşılayan aday miktarı (g). Oran sınırların dışındaysa null.
        /// İkisi de kalorisizse (ör. su) 1.
        /// </summary>
        private static decimal? KaloriOrani(PlanBesini asil, PlanBesini aday)
        {
            if (asil.Kcal100 <= 0 || aday.Kcal100 <= 0)
            {
                return asil.Kcal100 <= 0 && aday.Kcal100 <= 0 ? 1m : null;
            }

            var oran = asil.Kcal100 / aday.Kcal100;
            return oran is >= EnAzOran and <= EnCokOran ? oran : null;
        }

        /// <summary>Asıl besinin 100 g'ı yerine bu besinden konacak miktarın fiyatı. Fiyat bilinmiyorsa null.</summary>
        private static decimal? AsilYuzGramFiyati(PlanBesini asil, PlanBesini besin)
        {
            if (besin.Fiyat100 is not decimal fiyat)
            {
                return null;
            }

            return besin.BesinId == asil.BesinId ? fiyat : fiyat * (KaloriOrani(asil, besin) ?? 1m);
        }

        /// <summary>İki besinin enerjisinin protein / yağ / karbonhidrat paylarının farkı (0 ile 1 arası).</summary>
        private static double EnerjiFarki(PlanBesini a, PlanBesini b)
        {
            var (ap, ay, ak) = Paylar(a);
            var (bp, by, bk) = Paylar(b);
            return (Math.Abs(ap - bp) + Math.Abs(ay - by) + Math.Abs(ak - bk)) / 2;
        }

        private static (double Protein, double Yag, double Karb) Paylar(PlanBesini b)
        {
            var p = 4 * (double)b.Protein100;
            var y = 9 * (double)b.Yag100;
            var k = 4 * (double)b.Karb100;
            var toplam = p + y + k;
            return toplam <= 0 ? (0, 0, 0) : (p / toplam, y / toplam, k / toplam);
        }

        /// <summary>Besin listedekinin aynısıysa listedeki gram; değiştiyse kalorisi aynı kalacak gram (5 g'a yuvarlı).</summary>
        private static decimal Gram(PlanBesini asil, PlanBesini besin, decimal asilGram)
        {
            if (besin.BesinId == asil.BesinId)
            {
                return Math.Round(asilGram, 1, MidpointRounding.AwayFromZero);
            }

            var gram = asilGram * (KaloriOrani(asil, besin) ?? 1m);
            return gram >= 20
                ? Math.Round(gram / 5, MidpointRounding.AwayFromZero) * 5
                : Math.Max(1, Math.Round(gram, MidpointRounding.AwayFromZero));
        }

        private decimal Maliyet(Olay olay)
        {
            var asil = B(olay.Kalem);
            if (_cozum[asil.BesinId].BesinId is not int id || besinler[id].Fiyat100 is not decimal fiyat)
            {
                return 0;
            }

            return Gram(asil, besinler[id], olay.Kalem.Gram!.Value) * fiyat / 100m;
        }

        private PlanBesini B(PlanListeKalemi kalem) => besinler[kalem.BesinId!.Value];

        private bool Alerjik(PlanBesini b) => b.Alerjenler.Any(_alerjenler.Contains);

        private bool Yasak(PlanBesini b) => Alerjik(b) || _kesinler.Contains(b.BesinId);

        private static string Ornekler(List<string> adlar) =>
            adlar.Count <= 3 ? string.Join(", ", adlar) : string.Join(", ", adlar.Take(3)) + $" ve {adlar.Count - 3} tane daha";
    }

    /// <summary>Planın bir günündeki bir yuvaya düşen liste kalemi.</summary>
    private sealed record Olay(short GunNo, short Yuva, PlanListeKalemi Kalem);
}
