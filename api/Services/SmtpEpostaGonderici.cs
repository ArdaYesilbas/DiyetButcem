// [SMTP GÖNDERİCİ] E-postayı hostingdeki posta kutusu üzerinden SMTP ile gönderir (MailKit).
// Microsoft, yeni projelerde System.Net.Mail.SmtpClient yerine MailKit'i öneriyor; MailKit hem 587 (STARTTLS)
// hem 465 (SSL) portunu destekler. Turkticaret: smtp.turkticaret.net, 465, SSL.
using MailKit.Net.Smtp;
using MailKit.Security;
using MimeKit;

namespace DiyetButcemApi.Services;

public class SmtpEpostaGonderici(EpostaAyarlari ayarlar) : IEpostaGonderici
{
    /// <summary>
    /// Bağlanma, giriş ve gönderme toplamda en fazla bu kadar sürer. Uygulama bir isteği 20 saniye bekler;
    /// posta sunucusu yanıt vermezse kullanıcı bundan önce bir hata mesajı görsün.
    /// </summary>
    private static readonly TimeSpan ToplamSure = TimeSpan.FromSeconds(12);

    public async Task GonderAsync(EpostaMesaji mesaj)
    {
        var eposta = new MimeMessage();
        eposta.From.Add(new MailboxAddress(ayarlar.GonderenAd, ayarlar.Gonderen));
        eposta.To.Add(new MailboxAddress(mesaj.AliciAd, mesaj.AliciAdres));
        eposta.Subject = mesaj.Konu;
        eposta.Body = new BodyBuilder { TextBody = mesaj.Metin, HtmlBody = mesaj.Html }.ToMessageBody();

        // İstek iptal edilse bile (kullanıcı uygulamayı kapattı vb.) gönderim yarıda kesilmez; yalnızca süre sınırı var.
        using var sure = new CancellationTokenSource(ToplamSure);
        using var istemci = new SmtpClient();

        // 465'te bağlantı baştan SSL'dir, diğer portlarda STARTTLS zorunludur. Şifreleme kurulamazsa bağlantı kesilir;
        // şifre hiçbir zaman açık metin gitmez. Sunucunun sertifikası doğrulanır.
        var guvenlik = ayarlar.Port == 465 ? SecureSocketOptions.SslOnConnect : SecureSocketOptions.StartTls;
        await istemci.ConnectAsync(ayarlar.Sunucu, ayarlar.Port, guvenlik, sure.Token);
        await istemci.AuthenticateAsync(ayarlar.KullaniciAdi, ayarlar.Sifre, sure.Token);
        await istemci.SendAsync(eposta, sure.Token);

        try
        {
            await istemci.DisconnectAsync(true, sure.Token);
        }
        catch (Exception)
        {
            // E-posta zaten gönderildi; bağlantıyı kapatırken çıkan hata kullanıcıyı ilgilendirmez.
        }
    }
}
