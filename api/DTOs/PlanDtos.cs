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
