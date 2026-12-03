// [KULLANICI BİLGİSİ] Erişim token'ından giriş yapan kullanıcının id'sini okur.
using System.Security.Claims;

namespace DiyetButcemApi.Helpers;

public static class KullaniciBilgisi
{
    /// <summary>Token'daki kullanıcı id'si; token yoksa ya da id okunamazsa null.</summary>
    public static int? KullaniciId(this ClaimsPrincipal kullanici) =>
        int.TryParse(kullanici.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : null;
}
