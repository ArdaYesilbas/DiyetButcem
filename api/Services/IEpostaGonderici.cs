// [E-POSTA GÖNDERİCİ] E-posta göndermenin ortak arayüzü. Program.cs ayara göre birini seçer:
// SMTP ayarı varsa SmtpEpostaGonderici (gerçek gönderim), yoksa KonsolEpostaGonderici (yalnızca geliştirmede).
namespace DiyetButcemApi.Services;

/// <summary>Gönderilecek bir e-posta: düz metin ve HTML hâli birlikte gider, e-posta uygulaması uygun olanı gösterir.</summary>
public record EpostaMesaji(string AliciAdres, string AliciAd, string Konu, string Metin, string Html);

public interface IEpostaGonderici
{
    /// <summary>E-postayı gönderir. Gönderilemezse hata fırlatır.</summary>
    Task GonderAsync(EpostaMesaji mesaj);
}
