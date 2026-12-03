// [YETKİ POLİTİKALARI] Program.cs'te tanımlanan yetki politikalarının ve ilgili claim'lerin adları.
namespace DiyetButcemApi.Helpers;

public static class Politika
{
    /// <summary>
    /// Yalnızca e-postasını doğrulamış kullanıcılar. Profil, liste ve plan uçları bunu ister;
    /// doğrulamamış kullanıcı yalnızca kimlik uçlarını (kod iste, doğrula, çıkış) kullanabilir.
    /// </summary>
    public const string EpostaDogrulanmis = "EpostaDogrulanmis";

    /// <summary>Erişim token'ındaki claim: "true" ya da "false".</summary>
    public const string EpostaDogrulandiClaim = "eposta_dogrulandi";
}
