// [KİMLİK DTO'LARI] Kayıt, giriş ve oturum uçlarının istek ve yanıt şekilleri.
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

/// <summary>Oturum yenileme ve çıkışta telefonun gönderdiği refresh token.</summary>
public class RefreshTokenIstegi
{
    [Required(ErrorMessage = "Refresh token gerekli.")]
    public string RefreshToken { get; set; } = "";
}

public record KullaniciYaniti(int KullaniciId, string AdSoyad, string Email, string Rol);

public record TokenYaniti(string AccessToken, DateTime AccessTokenBitis, string RefreshToken, KullaniciYaniti Kullanici);
