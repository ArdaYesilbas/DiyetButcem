// [WEB SAYFALARI] Tarayıcıda açılan iki sayfa: gizlilik politikası (/gizlilik) ve hesap silme (/hesap-silme).
// Google Play, uygulama ve mağaza sayfası için bu iki adresi ister. Sayfalar Sayfalar klasöründedir ve DLL'e gömülür;
// iletişim adresi appsettings.json'daki Sayfalar:IletisimEpostasi'ndan gelir.
using System.Net;
using DiyetButcemApi.Helpers;
using Microsoft.AspNetCore.Mvc;

namespace DiyetButcemApi.Controllers;

[ApiController]
[ApiExplorerSettings(IgnoreApi = true)]
public class SayfaController(IConfiguration ayarlar) : ControllerBase
{
    // Sayfalardaki tek yer tutucu: iletişim e-postasının bağlantısı.
    private const string IletisimYeri = "{{ILETISIM_BAGLANTISI}}";

    [HttpGet("/gizlilik")]
    public ContentResult Gizlilik() => Sayfa("gizlilik.html");

    [HttpGet("/hesap-silme")]
    public ContentResult HesapSilme() => Sayfa("hesap-silme.html");

    private ContentResult Sayfa(string dosyaAdi)
    {
        var eposta = ayarlar["Sayfalar:IletisimEpostasi"]?.Trim();
        var baglanti = string.IsNullOrEmpty(eposta)
            ? "Google Play'deki geliştirici e-posta adresi"
            : $"<a href=\"mailto:{WebUtility.HtmlEncode(eposta)}\">{WebUtility.HtmlEncode(eposta)}</a>";

        var basliklar = Response.Headers;
        basliklar.CacheControl = "public, max-age=300";
        basliklar["X-Content-Type-Options"] = "nosniff";
        basliklar["Referrer-Policy"] = "no-referrer";
        // Sayfalar yalnızca kendi içindeki stil ve betiği, istekleri de yalnızca bu adrese gönderir.
        basliklar["Content-Security-Policy"] =
            "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; " +
            "img-src 'self' data:; base-uri 'none'; form-action 'self'; frame-ancestors 'none'";

        return Content(SayfaKaynaklari.Oku(dosyaAdi).Replace(IletisimYeri, baglanti), "text/html; charset=utf-8");
    }
}
