// [ARAMA] Türkçe metni harf farkı gözetmeden aramak için sadeleştirir: "Çilek", "ÇİLEK" ve "cilek" aynıdır.
using System.Text;

namespace DiyetButcemApi.Helpers;

public static class Arama
{
    /// <summary>
    /// Küçük harfe çevirir, Türkçe harfleri Latin karşılığına indirir (ç→c, ğ→g, ı/İ→i, ö→o, ş→s, ü→u)
    /// ve fazla boşlukları siler. Kültür ayarına bağlı değildir: sunucunun dili ne olursa olsun aynı sonucu verir.
    /// </summary>
    public static string Sadelestir(string? metin)
    {
        if (string.IsNullOrWhiteSpace(metin))
        {
            return "";
        }

        var sonuc = new StringBuilder(metin.Length);
        var oncekiBosluk = true;
        foreach (var harf in metin)
        {
            var c = harf switch
            {
                'Ç' or 'ç' => 'c',
                'Ğ' or 'ğ' => 'g',
                'I' or 'ı' or 'İ' or 'î' or 'Î' => 'i',
                'Ö' or 'ö' => 'o',
                'Ş' or 'ş' => 's',
                'Ü' or 'ü' or 'û' or 'Û' => 'u',
                'â' or 'Â' => 'a',
                _ => char.ToLowerInvariant(harf),
            };
            if (char.IsWhiteSpace(c))
            {
                if (oncekiBosluk)
                {
                    continue;
                }
                c = ' ';
                oncekiBosluk = true;
            }
            else
            {
                oncekiBosluk = false;
            }
            sonuc.Append(c);
        }

        return sonuc.ToString().TrimEnd();
    }

    /// <summary>
    /// Aranan sözcüğün addaki yeri: 0 ad onunla başlıyor, 1 bir sözcük onunla başlıyor, 2 adın içinde geçiyor,
    /// -1 geçmiyor. İkisi de <see cref="Sadelestir"/>'den geçmiş olmalı. Küçük sayı listede önce gelir.
    /// </summary>
    public static int Sira(string sadeAd, string sadeAranan)
    {
        if (sadeAd.StartsWith(sadeAranan, StringComparison.Ordinal))
        {
            return 0;
        }

        var yer = sadeAd.IndexOf(sadeAranan, StringComparison.Ordinal);
        if (yer < 0)
        {
            return -1;
        }

        // "Kuru fasulye" "fas" ile, "Süt (tam yağlı)" "tam" ile bir sözcüğün başında eşleşir.
        while (yer >= 0)
        {
            if (!char.IsLetterOrDigit(sadeAd[yer - 1]))
            {
                return 1;
            }
            yer = sadeAd.IndexOf(sadeAranan, yer + 1, StringComparison.Ordinal);
        }

        return 2;
    }
}
