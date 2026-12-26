// [KOD AMAÇLARI] DogrulamaKodu.Amac kolonunun alabileceği değerler (veritabanındaki CHECK kuralıyla aynı).
namespace DiyetButcemApi.Helpers;

public static class KodAmaci
{
    public const string EpostaDogrulama = "EpostaDogrulama";

    public const string SifreSifirlama = "SifreSifirlama";

    /// <summary>Web'deki hesap silme sayfası: uygulamaya giremeyen kullanıcı hesabını e-postaya gelen kodla siler.</summary>
    public const string HesapSilme = "HesapSilme";
}
