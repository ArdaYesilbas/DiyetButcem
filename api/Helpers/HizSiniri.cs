// [HIZ SINIRI] Program.cs'te tanımlanan istek sınırı politikalarının adları.
namespace DiyetButcemApi.Helpers;

public static class HizSiniri
{
    /// <summary>
    /// Kayıt, giriş ve şifre sıfırlama: aynı IP'den dakikada toplam en fazla 10 istek
    /// (şifre ve kod deneme saldırısına, başkası adına toplu e-posta gönderilmesine karşı).
    /// </summary>
    public const string Kimlik = "kimlik";
}
