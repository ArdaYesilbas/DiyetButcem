// [TOKEN KODU] Erişim token'ı (JWT) ve refresh token üretir.
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using DiyetButcemApi.Helpers;
using DiyetButcemApi.Models;
using Microsoft.IdentityModel.Tokens;

namespace DiyetButcemApi.Services;

public class TokenService(JwtAyarlari ayarlar)
{
    /// <summary>
    /// Kısa ömürlü erişim token'ı: kullanıcı id, ad, e-posta, rol ve e-postanın doğrulanıp doğrulanmadığı.
    /// E-posta doğrulanınca uygulamaya yeni token verilir; eski token'daki "false" en geç 60 dakikada geçersizleşir.
    /// </summary>
    public (string Token, DateTime Bitis) ErisimTokeniUret(Kullanici kullanici, string rol)
    {
        var bitis = DateTime.UtcNow.AddMinutes(ayarlar.ErisimDakika);

        var claims = new[]
        {
            new Claim(ClaimTypes.NameIdentifier, kullanici.KullaniciId.ToString()),
            new Claim(ClaimTypes.Name, kullanici.AdSoyad),
            new Claim(ClaimTypes.Email, kullanici.Email),
            new Claim(ClaimTypes.Role, rol),
            new Claim(Politika.EpostaDogrulandiClaim, kullanici.EpostaDogrulandi ? "true" : "false")
        };

        var anahtar = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(ayarlar.Anahtar));
        var token = new JwtSecurityToken(
            issuer: ayarlar.Issuer,
            audience: ayarlar.Audience,
            claims: claims,
            expires: bitis,
            signingCredentials: new SigningCredentials(anahtar, SecurityAlgorithms.HmacSha256));

        return (new JwtSecurityTokenHandler().WriteToken(token), bitis);
    }

    /// <summary>Refresh token: 32 rastgele bayt. Telefona metin hâli gider, veritabanına yalnızca özeti yazılır.</summary>
    public static string RefreshTokenUret()
    {
        var baytlar = RandomNumberGenerator.GetBytes(32);
        return Convert.ToBase64String(baytlar).TrimEnd('=').Replace('+', '-').Replace('/', '_');
    }

    /// <summary>Refresh token'ın SHA-256 özeti. Veritabanı sızsa bile token'ın kendisi okunamaz.</summary>
    public static byte[] Ozetle(string refreshToken) => SHA256.HashData(Encoding.UTF8.GetBytes(refreshToken));

    public DateTime RefreshBitisi() => DateTime.UtcNow.AddDays(ayarlar.YenilemeGun);
}
