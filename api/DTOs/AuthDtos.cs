// [KİMLİK DTO'LARI] Kayıt, giriş, oturum, e-posta doğrulama ve şifre sıfırlama uçlarının istek ve yanıt şekilleri.
using System.ComponentModel.DataAnnotations;

namespace DiyetButcemApi.DTOs;

public class KayitIstegi
{
    [Required(ErrorMessage = "Ad soyad gerekli.")]
    [StringLength(100, MinimumLength = 2, ErrorMessage = "Ad soyad 2 ile 100 karakter arasında olmalı.")]
    public string AdSoyad { get; set; } = "";

    [Required(ErrorMessage = "E-posta gerekli.")]
    [EmailAddress(ErrorMessage = "Geçerli bir e-posta yaz.")]
    [StringLength(150, ErrorMessage = "E-posta en fazla 150 karakter olabilir.")]
    public string Email { get; set; } = "";

    [Required(ErrorMessage = "Şifre gerekli.")]
    [StringLength(100, MinimumLength = 8, ErrorMessage = "Şifre en az 8 karakter olmalı.")]
    public string Sifre { get; set; } = "";
}

public class GirisIstegi
{
    [Required(ErrorMessage = "E-posta gerekli.")]
    [EmailAddress(ErrorMessage = "Geçerli bir e-posta yaz.")]
    public string Email { get; set; } = "";

    [Required(ErrorMessage = "Şifre gerekli.")]
    public string Sifre { get; set; } = "";
}

/// <summary>Telefonun Google'dan aldığı kimlik belgesi (ID token). Sunucu Google'ın anahtarlarıyla doğrular.</summary>
public class GoogleGirisIstegi
{
    [Required(ErrorMessage = "Google kimlik belgesi gerekli.")]
    [StringLength(4096, ErrorMessage = "Google kimlik belgesi çok uzun.")]
    public string IdToken { get; set; } = "";
}

/// <summary>Oturum yenileme ve çıkışta telefonun gönderdiği refresh token.</summary>
public class RefreshTokenIstegi
{
    [Required(ErrorMessage = "Refresh token gerekli.")]
    public string RefreshToken { get; set; } = "";
}

/// <summary>E-postaya gelen 6 haneli kod.</summary>
public class EpostaDogrulaIstegi
{
    [Required(ErrorMessage = "Kod gerekli.")]
    [RegularExpression("^[0-9]{6}$", ErrorMessage = "Kod 6 haneli bir sayı olmalı.")]
    public string Kod { get; set; } = "";
}

public class SifreSifirlamaKoduIstegi
{
    [Required(ErrorMessage = "E-posta gerekli.")]
    [EmailAddress(ErrorMessage = "Geçerli bir e-posta yaz.")]
    public string Email { get; set; } = "";
}

public class SifreSifirlaIstegi
{
    [Required(ErrorMessage = "E-posta gerekli.")]
    [EmailAddress(ErrorMessage = "Geçerli bir e-posta yaz.")]
    public string Email { get; set; } = "";

    [Required(ErrorMessage = "Kod gerekli.")]
    [RegularExpression("^[0-9]{6}$", ErrorMessage = "Kod 6 haneli bir sayı olmalı.")]
    public string Kod { get; set; } = "";

    [Required(ErrorMessage = "Yeni şifre gerekli.")]
    [StringLength(100, MinimumLength = 8, ErrorMessage = "Şifre en az 8 karakter olmalı.")]
    public string YeniSifre { get; set; } = "";
}

/// <summary>Web'deki hesap silme sayfası: kodun gideceği e-posta.</summary>
public class HesapSilmeKoduIstegi
{
    [Required(ErrorMessage = "E-posta gerekli.")]
    [EmailAddress(ErrorMessage = "Geçerli bir e-posta yaz.")]
    public string Email { get; set; } = "";
}

/// <summary>Web'deki hesap silme sayfası: e-posta ve ona gelen 6 haneli kod.</summary>
public class HesapSilIstegi
{
    [Required(ErrorMessage = "E-posta gerekli.")]
    [EmailAddress(ErrorMessage = "Geçerli bir e-posta yaz.")]
    public string Email { get; set; } = "";

    [Required(ErrorMessage = "Kod gerekli.")]
    [RegularExpression("^[0-9]{6}$", ErrorMessage = "Kod 6 haneli bir sayı olmalı.")]
    public string Kod { get; set; } = "";
}

public record KullaniciYaniti(int KullaniciId, string AdSoyad, string Email, string Rol, bool EpostaDogrulandi);

public record TokenYaniti(string AccessToken, DateTime AccessTokenBitis, string RefreshToken, KullaniciYaniti Kullanici);
