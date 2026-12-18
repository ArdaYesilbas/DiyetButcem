// [PROFİL DTO'LARI] Profil (bütçe, dönem, alerjiler, sevmediği besinler) uçlarının istek ve yanıt şekilleri.
using System.ComponentModel.DataAnnotations;

namespace DiyetButcemApi.DTOs;

public record AlerjenYaniti(int AlerjenId, string Ad);

/// <summary>
/// Profil ekranının bütün bilgisi. Butce null ise kullanıcı henüz bütçe girmemiştir.
/// AlerjiOnayi: kullanıcı alerji bilgisinin saklanmasına açık rıza vermiş mi (KVKK, sağlık verisi).
/// Sevmedikler: planlarda önerilmeyecek besinler, Türkçe alfabe sırasıyla. Kesin olanlar hiçbir planda yer almaz;
/// diğerleri mümkünse değiştirilir.
/// </summary>
public record ProfilYaniti(
    string AdSoyad,
    string Email,
    decimal? Butce,
    string Donem,
    bool AlerjiOnayi,
    IReadOnlyList<AlerjenYaniti> Alerjenler,
    IReadOnlyList<SevmedikYaniti> Sevmedikler);

/// <summary>Sevmediği besin. Kesin: alerji gibi hiçbir planda yer almaz (yerine benzeri gelir ya da çıkarılır).</summary>
public record SevmedikYaniti(int BesinId, string Ad, string Grup, bool Kesin);

public class ProfilGuncelleIstegi
{
    [Required(ErrorMessage = "Ad soyad gerekli.")]
    [StringLength(100, MinimumLength = 2, ErrorMessage = "Ad soyad 2 ile 100 karakter arasında olmalı.")]
    public string AdSoyad { get; set; } = "";

    /// <summary>Dönem başına bütçe (TL). Boş bırakılabilir.</summary>
    // Sınırlar double: çok büyük bir sayı gelirse int'e çevirmeye çalışıp hata vermesin, yalnızca reddedilsin.
    [Range(1.0, 1_000_000.0, ErrorMessage = "Bütçe 1 ile 1.000.000 TL arasında olmalı.")]
    public decimal? Butce { get; set; }

    /// <summary>Bütçe ve plan dönemi: "Hafta" ya da "Ay".</summary>
    [Required(ErrorMessage = "Dönem gerekli.")]
    [RegularExpression("^(Hafta|Ay)$", ErrorMessage = "Dönem Hafta ya da Ay olmalı.")]
    public string Donem { get; set; } = "Hafta";
}

public class AlerjenGuncelleIstegi
{
    /// <summary>Kullanıcının alerjen listesinin yeni hâli. Boş liste: alerjim yok ya da bilgimi sil.</summary>
    [Required(ErrorMessage = "Alerjen listesi gerekli.")]
    [MaxLength(50, ErrorMessage = "En fazla 50 alerjen seçilebilir.")]
    public List<int> AlerjenIdleri { get; set; } = [];

    /// <summary>
    /// Alerji sağlık verisidir; KVKK'ya göre saklamak için kullanıcının açık rızası gerekir.
    /// Liste doluysa bu true olmalı. Rıza geri alınırsa (false ve boş liste) alerjiler silinir.
    /// </summary>
    public bool AcikRiza { get; set; }
}
