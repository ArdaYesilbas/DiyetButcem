// [HIZ SINIRI] Program.cs'te tanımlanan istek sınırı politikalarının adları.
namespace DiyetButcemApi.Helpers;

public static class HizSiniri
{
    /// <summary>Kayıt ve giriş: aynı IP'den dakikada en fazla 10 istek (şifre deneme saldırısına karşı).</summary>
    public const string Kimlik = "kimlik";
}
