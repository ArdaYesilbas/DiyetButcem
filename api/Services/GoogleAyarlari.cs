// [GOOGLE AYARLARI] Google ile giriş: Google Cloud'daki "Web application" türündeki OAuth istemcisinin kimliği.
namespace DiyetButcemApi.Services;

public class GoogleAyarlari
{
    public const string Bolum = "Google";

    /// <summary>
    /// Web istemcisinin kimliği (sonu .apps.googleusercontent.com). Gizli değildir: telefondaki uygulama da aynı
    /// değeri kullanır. Boşsa Google ile giriş kapalıdır (uç 503 döner).
    /// </summary>
    public string IstemciKimligi { get; set; } = "";

    public bool Tanimli => !string.IsNullOrWhiteSpace(IstemciKimligi);
}
