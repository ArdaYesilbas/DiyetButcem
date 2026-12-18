// [GOOGLE KİMLİK] Telefondan gelen Google kimlik belgesini (ID token) Google'ın yayımladığı açık anahtarlarla doğrular.
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Protocols;
using Microsoft.IdentityModel.Protocols.OpenIdConnect;
using Microsoft.IdentityModel.Tokens;

namespace DiyetButcemApi.Services;

/// <summary>Doğrulanmış Google hesabı. GoogleId, Google'ın hesaba verdiği değişmeyen kimliktir ("sub").</summary>
public record GoogleKimligi(string GoogleId, string Email, bool EpostaDogrulandi, string? Ad);

public class GoogleKimlikDogrulayici(GoogleAyarlari ayarlar, ILogger<GoogleKimlikDogrulayici> logger)
{
    private static readonly string[] Yayincilar = ["https://accounts.google.com", "accounts.google.com"];

    // Google'ın imza anahtarları bu belgede listelenir; anahtarlar düzenli değiştiği için önbellekte tutulur ve
    // kendiliğinden yenilenir. Bir kez oluşturulur (servis tekil kaydedilir).
    private readonly ConfigurationManager<OpenIdConnectConfiguration> _yapilandirma = new(
        "https://accounts.google.com/.well-known/openid-configuration",
        new OpenIdConnectConfigurationRetriever(),
        new HttpDocumentRetriever { RequireHttps = true });

    private readonly JsonWebTokenHandler _isleyici = new();

    /// <summary>
    /// Belge Google'dan geliyorsa, bu uygulama için verilmişse ve süresi geçmediyse kimliği döner; değilse null.
    /// </summary>
    public async Task<GoogleKimligi?> DogrulaAsync(string idToken, CancellationToken iptal)
    {
        TokenValidationResult? sonuc = null;
        for (var deneme = 0; deneme < 2; deneme++)
        {
            var yapilandirma = await _yapilandirma.GetConfigurationAsync(iptal);
            sonuc = await _isleyici.ValidateTokenAsync(idToken, new TokenValidationParameters
            {
                ValidIssuers = Yayincilar,
                ValidAudience = ayarlar.IstemciKimligi,
                IssuerSigningKeys = yapilandirma.SigningKeys,
                ValidateIssuer = true,
                ValidateAudience = true,
                ValidateLifetime = true,
                ValidateIssuerSigningKey = true,
                ClockSkew = TimeSpan.FromMinutes(2)
            });

            // Google anahtarlarını yeni değiştirdiyse belge önbellekteki anahtarlarla doğrulanamaz: bir kez yenile.
            if (sonuc.IsValid || sonuc.Exception is not SecurityTokenSignatureKeyNotFoundException)
            {
                break;
            }
            _yapilandirma.RequestRefresh();
        }

        if (sonuc is not { IsValid: true })
        {
            logger.LogInformation("Google kimlik belgesi doğrulanamadı: {Hata}", sonuc?.Exception?.Message);
            return null;
        }

        var bilgiler = sonuc.Claims;
        string? Metin(string ad) => bilgiler.TryGetValue(ad, out var deger) ? deger?.ToString() : null;

        var googleId = Metin("sub");
        var email = Metin("email");
        if (string.IsNullOrWhiteSpace(googleId) || string.IsNullOrWhiteSpace(email))
        {
            return null;
        }

        // "email_verified" belgede true/false ya da "true"/"false" olarak gelebilir.
        var dogrulandi = bilgiler.TryGetValue("email_verified", out var ham)
            && (ham is bool b ? b : string.Equals(ham?.ToString(), "true", StringComparison.OrdinalIgnoreCase));

        return new GoogleKimligi(googleId, email, dogrulandi, Metin("name"));
    }
}
