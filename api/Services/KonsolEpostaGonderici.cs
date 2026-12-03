// [KONSOL GÖNDERİCİ] Yalnızca geliştirmede: SMTP ayarı yoksa e-posta gönderilmez, konusu API'nin çıktısına yazılır.
// Kodlar konuda olduğu için bilgisayarda denerken kodu "dotnet run" penceresinden okursun; hostingin
// e-posta kotası harcanmaz.
namespace DiyetButcemApi.Services;

public class KonsolEpostaGonderici(ILogger<KonsolEpostaGonderici> logger) : IEpostaGonderici
{
    public Task GonderAsync(EpostaMesaji mesaj)
    {
        logger.LogWarning(
            "[GELİŞTİRME] E-posta gönderilmedi (Eposta ayarı yok). Alıcı: {Alici} | Konu: {Konu}",
            mesaj.AliciAdres, mesaj.Konu);
        return Task.CompletedTask;
    }
}
