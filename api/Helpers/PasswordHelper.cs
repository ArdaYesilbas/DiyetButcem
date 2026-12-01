// [ŞİFRE KODU] Şifreyi PBKDF2-SHA256 (100.000 tur, kullanıcıya özel 16 bayt salt) ile özetler ve doğrular.
using System.Security.Cryptography;

namespace DiyetButcemApi.Helpers;

public static class PasswordHelper
{
    private const int SaltBoyutu = 16;
    private const int OzetBoyutu = 32;
    private const int Tur = 100_000;

    public static (byte[] Salt, byte[] Ozet) Uret(string sifre)
    {
        var salt = RandomNumberGenerator.GetBytes(SaltBoyutu);
        return (salt, Hesapla(sifre, salt));
    }

    public static bool Dogrula(string sifre, byte[] salt, byte[] kayitliOzet)
    {
        // Sabit süreli karşılaştırma: süre farkından şifre hakkında bilgi sızmaz.
        return CryptographicOperations.FixedTimeEquals(Hesapla(sifre, salt), kayitliOzet);
    }

    private static byte[] Hesapla(string sifre, byte[] salt) =>
        Rfc2898DeriveBytes.Pbkdf2(sifre, salt, Tur, HashAlgorithmName.SHA256, OzetBoyutu);
}
