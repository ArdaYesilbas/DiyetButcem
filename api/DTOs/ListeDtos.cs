// [LİSTE DTO'LARI] Diyet listesi uçlarının (listeleme, kaydetme, fotoğraftan okuma) istek ve yanıt şekilleri.
using System.ComponentModel.DataAnnotations;

namespace DiyetButcemApi.DTOs;

/// <summary>Listelerim ekranındaki satır. EslesmeyenSayisi: besini ya da gramı belli olmayan kalem sayısı.</summary>
public record ListeOzetYaniti(
    int DiyetListesiId,
    string Baslik,
    string Kaynak,
    string? DiyetTuru,
    DateTime OlusturmaTarihi,
    int KalemSayisi,
    int EslesmeyenSayisi);

/// <summary>
/// Listenin bir kalemi. Fotoğraftan okunmuş ama henüz kaydedilmemiş kalemde ListeKalemiId null'dır.
/// Aynı öğünde aynı SecenekNo (0 değilse) "veya"lı seçeneklerdir.
/// </summary>
public record ListeKalemiYaniti(
    int? ListeKalemiId,
    string Ogun,
    string HamMetin,
    int? BesinId,
    string? BesinAd,
    decimal? Miktar,
    string? Birim,
    decimal? Gram,
    byte SecenekNo,
    short Sira);

public record ListeYaniti(
    int DiyetListesiId,
    string Baslik,
    string Kaynak,
    string? DiyetTuru,
    DateTime OlusturmaTarihi,
    IReadOnlyList<ListeKalemiYaniti> Kalemler);

/// <summary>Fotoğraftan okunan, henüz kaydedilmemiş liste. Kullanıcı düzeltip kaydeder. KalanHak: bugünkü okuma hakkı.</summary>
public record ListeTaslagiYaniti(
    string Baslik,
    string? DiyetTuru,
    IReadOnlyList<ListeKalemiYaniti> Kalemler,
    IReadOnlyList<string> Uyarilar,
    int KalanHak);

public class ListeKalemiIstegi
{
    /// <summary>Var olan kalem güncelleniyorsa id'si; yeni kalemde boş.</summary>
    public int? ListeKalemiId { get; set; }

    [Required(ErrorMessage = "Öğün gerekli.")]
    [RegularExpression("^(kahvalti|ara1|ogle|ara2|aksam|gece)$", ErrorMessage = "Öğün geçersiz.")]
    public string Ogun { get; set; } = "";

    /// <summary>Listede yazan metin. Boşsa besin adı ve miktardan oluşturulur.</summary>
    [StringLength(200, ErrorMessage = "Kalem metni en fazla 200 karakter olabilir.")]
    public string? HamMetin { get; set; }

    public int? BesinId { get; set; }

    [Range(0.01, 10_000.0, ErrorMessage = "Miktar 0 ile 10.000 arasında olmalı.")]
    public decimal? Miktar { get; set; }

    /// <summary>"g", "ml" ya da besinin ev ölçülerinden biri ("su bardağı").</summary>
    [StringLength(30, ErrorMessage = "Birim en fazla 30 karakter olabilir.")]
    public string? Birim { get; set; }

    /// <summary>Birimden hesaplanamazsa kullanılır (ör. fotoğraftan okunan tahmin).</summary>
    [Range(0.1, 5_000.0, ErrorMessage = "Gram 0 ile 5.000 arasında olmalı.")]
    public decimal? Gram { get; set; }

    [Range(0, 20, ErrorMessage = "Seçenek numarası 0 ile 20 arasında olmalı.")]
    public byte SecenekNo { get; set; }
}

public class ListeKaydetIstegi
{
    [Required(ErrorMessage = "Liste adı gerekli.")]
    [StringLength(100, MinimumLength = 1, ErrorMessage = "Liste adı en fazla 100 karakter olabilir.")]
    public string Baslik { get; set; } = "";

    /// <summary>"Foto" (fotoğraftan okundu) ya da "Elle".</summary>
    [RegularExpression("^(Foto|Elle)$", ErrorMessage = "Kaynak Foto ya da Elle olmalı.")]
    public string Kaynak { get; set; } = "Elle";

    /// <summary>Boş, "Ketojenik", "Vejetaryen" ya da "Vegan". Değişimlerde bu türe uymayan besin önerilmez.</summary>
    [RegularExpression("^(Ketojenik|Vejetaryen|Vegan)$", ErrorMessage = "Diyet türü geçersiz.")]
    public string? DiyetTuru { get; set; }

    [Required(ErrorMessage = "Kalemler gerekli.")]
    [MinLength(1, ErrorMessage = "Listede en az bir kalem olmalı.")]
    [MaxLength(150, ErrorMessage = "Bir listede en fazla 150 kalem olabilir.")]
    public List<ListeKalemiIstegi> Kalemler { get; set; } = [];
}

/// <summary>Fotoğraftan okuma isteği (multipart/form-data).</summary>
public class ListeOkuIstegi
{
    [Required(ErrorMessage = "Fotoğraf gerekli.")]
    public IFormFile? Fotograf { get; set; }

    /// <summary>Kullanıcı fotoğrafın Google'ın yapay zekâ hizmetine gönderilmesini onayladı mı?</summary>
    public bool Onay { get; set; }
}
