// [E-POSTA ŞABLONLARI] Doğrulama ve şifre sıfırlama kodu e-postalarının metni.
// Kod konuda da yazar: telefonun bildiriminde görünür, e-postayı açmadan okunabilir.
using System.Net;
using DiyetButcemApi.Helpers;

namespace DiyetButcemApi.Services;

public static class EpostaSablonlari
{
    public static EpostaMesaji Kod(string amac, string aliciAdres, string adSoyad, string kod, int gecerlilikDakika)
    {
        var sifreSifirlama = amac == KodAmaci.SifreSifirlama;
        var ad = adSoyad.Trim().Split(' ')[0];

        var konu = sifreSifirlama
            ? $"DiyetBütçem şifre sıfırlama kodun: {kod}"
            : $"DiyetBütçem doğrulama kodun: {kod}";
        var amacCumlesi = sifreSifirlama
            ? "Şifreni sıfırlamak için kodun:"
            : "E-posta adresini doğrulamak için kodun:";
        var uyari = sifreSifirlama
            ? "Şifre sıfırlamayı sen istemediysen bu e-postayı yok say; şifren değişmez."
            : "Bu hesabı sen açmadıysan bu e-postayı yok sayabilirsin.";

        var metin =
            $"Merhaba {ad},\n\n" +
            $"{amacCumlesi} {kod}\n\n" +
            $"Kod {gecerlilikDakika} dakika geçerli. {uyari}\n\n" +
            "DiyetBütçem";

        // Ad kullanıcıdan geldiği için HTML'e kodlanarak yazılır.
        var html =
            "<div style=\"font-family:Arial,sans-serif;font-size:16px;color:#222;max-width:480px\">" +
            $"<p>Merhaba {WebUtility.HtmlEncode(ad)},</p>" +
            $"<p>{amacCumlesi}</p>" +
            "<p style=\"font-size:32px;font-weight:bold;letter-spacing:6px;color:#2E7D32;margin:16px 0\">" +
            $"{kod}</p>" +
            $"<p>Kod {gecerlilikDakika} dakika geçerli. {uyari}</p>" +
            "<p style=\"color:#777\">DiyetBütçem</p>" +
            "</div>";

        return new EpostaMesaji(aliciAdres, adSoyad, konu, metin, html);
    }
}
