// [YAPAY ZEKÂ AYARLARI] Diyet listesi fotoğrafını okuyan Gemini API'nin anahtarı, modelleri ve günlük sınırları.
namespace DiyetButcemApi.Services;

public class YapayZekaAyarlari
{
    public const string Bolum = "YapayZeka";

    /// <summary>Google AI Studio'dan alınan anahtar. Gizlidir: yalnızca appsettings.Local/Production.json'da durur.</summary>
    public string Anahtar { get; set; } = "";

    /// <summary>
    /// Sırayla denenen modeller. İlki bulunamazsa, kotası dolmuşsa ya da zamanında yanıt vermezse sonraki denenir.
    /// İlk sırada Flash-Lite durur: 19 Aralık 2026'da listeyi 2 saniyede okurken Flash 55 saniyede yanıt veremedi.
    /// "-latest" adları Google'ın en yeni modellerini gösterir; model adları değişince kod değişmeden çalışır.
    /// </summary>
    public List<string> Modeller { get; set; } = [];

    /// <summary>
    /// Modelin düşünme düzeyi (Gemini 3 ve sonrası: "low", "medium", "high"; bazı modellerde "minimal"). Liste okumak için
    /// "low" yeter ve en hızlısıdır. Boş bırakılırsa modelin varsayılanı ("medium") kullanılır; o zaman okuma bir
    /// dakikayı geçip zaman aşımına düşebiliyor (18 Aralık 2026'da yaşandı).
    /// </summary>
    public string DusunmeDuzeyi { get; set; } = "low";

    /// <summary>
    /// Bir kullanıcının 24 saatte okutabileceği liste sayısı. Yalnızca liste çıkan okumalar sayılır: fotoğrafta liste
    /// bulunamazsa ya da Google'a ulaşılamazsa hak düşmez.
    /// </summary>
    public int KisiBasinaGunluk { get; set; } = 10;

    /// <summary>
    /// Bir kullanıcının 24 saatteki bütün denemeleri (liste çıkmayanlar dahil). Liste olmayan fotoğraflarla ücretsiz
    /// katmanın günlük sınırı tüketilmesin diye.
    /// </summary>
    public int KisiBasinaDenemeGunluk { get; set; } = 30;

    /// <summary>Bütün kullanıcıların 24 saatteki toplamı (ücretsiz katmanın günlük sınırının altında tutulur).</summary>
    public int GunlukToplam { get; set; } = 200;

    public bool Tanimli => !string.IsNullOrWhiteSpace(Anahtar) && Modeller.Count > 0;
}
