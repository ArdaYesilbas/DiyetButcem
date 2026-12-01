// [JWT AYARLARI] appsettings'teki "Jwt" bölümü.
// İmza anahtarı: geliştirmede appsettings.Development.json'da, sunucuda git'e girmeyen appsettings.Production.json'da.
using System.Text;

namespace DiyetButcemApi.Services;

public class JwtAyarlari
{
    public const string Bolum = "Jwt";

    /// <summary>appsettings.Development.json'daki anahtar bu önekle başlar; sunucuda kabul edilmez.</summary>
    public const string GelistirmeOneki = "GELISTIRME-";

    /// <summary>İmza anahtarı. HMAC-SHA256 için en az 32 bayt olmalı.</summary>
    public string Anahtar { get; set; } = "";

    public string Issuer { get; set; } = "DiyetButcemApi";

    public string Audience { get; set; } = "DiyetButcemMobil";

    /// <summary>Erişim token'ının ömrü (dakika).</summary>
    public int ErisimDakika { get; set; } = 60;

    /// <summary>Refresh token'ın ömrü (gün).</summary>
    public int YenilemeGun { get; set; } = 30;

    public void Dogrula(bool gelistirmeOrtami)
    {
        if (Encoding.UTF8.GetByteCount(Anahtar) < 32)
        {
            throw new InvalidOperationException(
                "Jwt:Anahtar en az 32 karakter olmalı. Sunucuda appsettings.Production.json dosyasına yazılır.");
        }

        if (!gelistirmeOrtami && Anahtar.StartsWith(GelistirmeOneki, StringComparison.Ordinal))
        {
            throw new InvalidOperationException(
                "Sunucuda geliştirme anahtarı kullanılamaz. appsettings.Production.json dosyasına yeni ve rastgele " +
                "bir Jwt:Anahtar yaz.");
        }

        if (ErisimDakika <= 0 || YenilemeGun <= 0)
        {
            throw new InvalidOperationException("Jwt:ErisimDakika ve Jwt:YenilemeGun sıfırdan büyük olmalı.");
        }
    }
}
