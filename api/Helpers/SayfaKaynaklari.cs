// [SAYFA KAYNAKLARI] Sayfalar klasöründeki HTML dosyalarını DLL'in içinden okur (DiyetButcemApi.csproj'daki
// EmbeddedResource satırı). Her sayfa bir kez okunup bellekte tutulur.
using System.Collections.Concurrent;
using System.Text;

namespace DiyetButcemApi.Helpers;

public static class SayfaKaynaklari
{
    private static readonly ConcurrentDictionary<string, string> Okunanlar = new();

    /// <summary>"gizlilik.html" gibi dosya adıyla sayfanın HTML'i.</summary>
    public static string Oku(string dosyaAdi) => Okunanlar.GetOrAdd(dosyaAdi, ad =>
    {
        using var akis = typeof(SayfaKaynaklari).Assembly.GetManifestResourceStream("Sayfalar." + ad)
            ?? throw new InvalidOperationException(
                $"Sayfa bulunamadı: {ad}. DiyetButcemApi.csproj'daki EmbeddedResource satırına bak.");
        using var okuyucu = new StreamReader(akis, Encoding.UTF8);
        return okuyucu.ReadToEnd();
    });
}
