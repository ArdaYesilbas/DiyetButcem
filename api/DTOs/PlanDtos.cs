// [PLAN DTO'LARI] Plan uçlarının istek ve yanıt şekilleri.
using System.ComponentModel.DataAnnotations;

namespace DiyetButcemApi.DTOs;

public class PlanOlusturIstegi
{
    [Range(1, int.MaxValue, ErrorMessage = "Bir liste seç.")]
    public int DiyetListesiId { get; set; }

    /// <summary>7 (bir hafta) ya da 30 (bir ay).</summary>
    [RegularExpression("^(7|30)$", ErrorMessage = "Plan 7 ya da 30 günlük olabilir.")]
    public short GunSayisi { get; set; } = 7;

    /// <summary>Boşsa bugün (Türkiye saati).</summary>
    public DateOnly? BaslangicTarihi { get; set; }
}

/// <summary>Planlarım listesindeki satır.</summary>
public record PlanOzetYaniti(
    int DiyetPlaniId,
    int DiyetListesiId,
    string ListeBaslik,
    DateOnly BaslangicTarihi,
    short GunSayisi,
    decimal Butce,
    decimal TahminiMaliyet,
    DateTime OlusturmaTarihi);

/// <summary>
/// Planın bir kalemi. DegisimNedeni boşsa besin listedekinin aynısıdır; doluysa AsilBesinAd listedeki besindir.
/// FiyatVar false ise Maliyet 0'dır (besinin fiyatı bilinmiyor).
/// </summary>
public record PlanKalemiYaniti(
    int PlanKalemiId,
    short GunNo,
    string Ogun,
    int BesinId,
    string BesinAd,
    decimal Gram,
    decimal Maliyet,
    bool FiyatVar,
    string? DegisimNedeni,
    string? AsilBesinAd,
    string? HamMetin,
    short Sira);

/// <summary>Planım'da bir kalemin yerine konabilecek besin. Maliyet fiyatı bilinmiyorsa null.</summary>
public record KalemSecenegiYaniti(int BesinId, string BesinAd, decimal Gram, decimal? Maliyet, bool ListedekiBesin, bool AyniTur);

/// <summary>
/// Bir plan kaleminin değiştirme seçenekleri, en uygunu önce. AsilBesinAd: plan listedeki besini değiştirmişse
/// listedeki besin. AyniKalemSayisi: "bütün günlerde" seçilirse değişecek kalem (gün) sayısı.
/// </summary>
public record KalemSecenekleriYaniti(
    int PlanKalemiId,
    int BesinId,
    string BesinAd,
    decimal Gram,
    decimal Maliyet,
    bool FiyatVar,
    string? AsilBesinAd,
    int AyniKalemSayisi,
    IReadOnlyList<KalemSecenegiYaniti> Secenekler);

public class KalemDegistirIstegi
{
    [Range(1, int.MaxValue, ErrorMessage = "Yerine konacak besini seç.")]
    public int BesinId { get; set; }

    /// <summary>true: bu kalem planın bütün günlerinde (listedeki aynı satır) değişir; false: yalnızca bu günde.</summary>
    public bool TumGunler { get; set; } = true;

    /// <summary>true: değiştirilen besin sevmediğin besinlere de eklenir; sonraki planlarda yerine başkası gelir.</summary>
    public bool SevmediklereEkle { get; set; }
}

/// <summary>
/// Alışveriş listesinin bir satırı. PlanGrami plandaki toplam (yenilebilir) gramdır; Miktar ve Birim markette
/// alınacak, yukarı yuvarlanmış miktardır ("12 adet", "1,4 kg", "2,1 L"). Tutar fiyatı bilinmiyorsa null.
/// </summary>
public record AlisverisKalemiYaniti(
    int BesinId,
    string BesinAd,
    string Grup,
    decimal PlanGrami,
    decimal Miktar,
    string Birim,
    decimal? Tutar);

/// <summary>Planın (ya da bir haftasının, IlkGun-SonGun) alışveriş listesi. FiyatsizVar: tutara katılmayan besin var.</summary>
public record AlisverisYaniti(
    int DiyetPlaniId,
    string ListeBaslik,
    DateOnly BaslangicTarihi,
    short GunSayisi,
    short IlkGun,
    short SonGun,
    decimal ToplamTutar,
    bool FiyatsizVar,
    IReadOnlyList<AlisverisKalemiYaniti> Kalemler);

/// <summary>Plan. Uyarilar yalnızca plan oluşturulurken dolu gelir.</summary>
public record PlanYaniti(
    int DiyetPlaniId,
    int DiyetListesiId,
    string ListeBaslik,
    DateOnly BaslangicTarihi,
    short GunSayisi,
    decimal Butce,
    decimal TahminiMaliyet,
    DateTime OlusturmaTarihi,
    IReadOnlyList<PlanKalemiYaniti> Kalemler,
    IReadOnlyList<string> Uyarilar);
