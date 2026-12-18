// [BESİN DTO'LARI] Besin arama ve "sevmediğim besinler" uçlarının istek ve yanıt şekilleri.
using System.ComponentModel.DataAnnotations;

namespace DiyetButcemApi.DTOs;

/// <summary>Ev ölçüsü: "1 su bardağı" = 206,3 g gibi. Gram, besinin yenilebilir kısmıdır.</summary>
public record BesinOlcuYaniti(string Birim, decimal Gram);

/// <summary>
/// Fiyat bir paket içindir; PaketGram paketteki yenilebilir gramdır (1 kg muz için 640 g).
/// Fiyat100Gram = PaketFiyat / PaketGram * 100, kuruşa yuvarlanmış.
/// </summary>
public record BesinFiyatYaniti(decimal PaketFiyat, decimal PaketGram, decimal Fiyat100Gram, DateOnly? Tarih);

/// <summary>Besin değerleri 100 g içindir; karbonhidrat lif hariçtir. Fiyatı bilinmeyen besinde Fiyat null.</summary>
public record BesinYaniti(
    int BesinId,
    string Ad,
    int BesinGrubuId,
    string Grup,
    decimal Kcal100,
    decimal Protein100,
    decimal Yag100,
    decimal Karb100,
    bool KetoUygun,
    bool Vejetaryen,
    bool Vegan,
    IReadOnlyList<AlerjenYaniti> Alerjenler,
    IReadOnlyList<BesinOlcuYaniti> Olculer,
    BesinFiyatYaniti? Fiyat,
    string? Kaynak);

public record BesinGrubuYaniti(int BesinGrubuId, string Ad, int BesinSayisi);

public class SevmedikGuncelleIstegi
{
    /// <summary>Sevmediği besinlerin yeni listesi. Boş liste: hepsini kaldır.</summary>
    [Required(ErrorMessage = "Besin listesi gerekli.")]
    [MaxLength(200, ErrorMessage = "En fazla 200 besin seçilebilir.")]
    public List<int> BesinIdleri { get; set; } = [];

    /// <summary>
    /// Bunlardan kesin kaçınılacak olanlar: alerji gibi hiçbir planda yer almaz. Eski uygulama sürümü göndermez;
    /// gönderilmezse hiçbiri kesin değildir.
    /// </summary>
    [MaxLength(200, ErrorMessage = "En fazla 200 besin seçilebilir.")]
    public List<int>? KesinIdleri { get; set; }
}
