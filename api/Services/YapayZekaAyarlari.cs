// [YAPAY ZEKÂ AYARLARI] Diyet listesi fotoğrafını okuyan Gemini API'nin anahtarı, modelleri ve günlük sınırları.
namespace DiyetButcemApi.Services;

public class YapayZekaAyarlari
{
    public const string Bolum = "YapayZeka";

    /// <summary>Google AI Studio'dan alınan anahtar. Gizlidir: yalnızca appsettings.Local/Production.json'da durur.</summary>
    public string Anahtar { get; set; } = "";

    /// <summary>
    /// Sırayla denenen modeller. İlki bulunamazsa ya da kotası dolmuşsa sonraki denenir. "-latest" adları Google'ın
    /// en yeni Flash modellerini gösterir; model adları değişince kod değişmeden çalışmaya devam eder.
    /// </summary>
    public List<string> Modeller { get; set; } = [];

    /// <summary>Bir kullanıcının 24 saatte okutabileceği fotoğraf sayısı.</summary>
    public int KisiBasinaGunluk { get; set; } = 10;

    /// <summary>Bütün kullanıcıların 24 saatteki toplamı (ücretsiz katmanın günlük sınırının altında tutulur).</summary>
    public int GunlukToplam { get; set; } = 200;

    public bool Tanimli => !string.IsNullOrWhiteSpace(Anahtar) && Modeller.Count > 0;
}
