// [SIRALAMA] Türkçe alfabeye göre metin sıralaması (Ç, Ğ, İ, Ö, Ş, Ü doğru yerde).
using System.Globalization;

namespace DiyetButcemApi.Helpers;

public static class Siralama
{
    public static readonly StringComparer Turkce = StringComparer.Create(CultureInfo.GetCultureInfo("tr-TR"), ignoreCase: true);
}
