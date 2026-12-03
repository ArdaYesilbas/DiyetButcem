// [E-POSTA AYARLARI] appsettings'teki "Eposta" bölümü: doğrulama ve şifre sıfırlama kodlarını gönderen hesap.
// Sunucu adı ve şifre git'e girmez: sunucuda appsettings.Production.json'da, istenirse bilgisayarda
// appsettings.Local.json'da durur. Bilgisayarda bu bölüm boşsa kodlar e-postayla gitmez, API'nin çıktısına yazılır.
namespace DiyetButcemApi.Services;

public class EpostaAyarlari
{
    public const string Bolum = "Eposta";

    /// <summary>Giden posta (SMTP) sunucusunun adı. Turkticaret'te smtp.turkticaret.net.</summary>
    public string Sunucu { get; set; } = "";

    /// <summary>465 (SSL, Turkticaret'in portu) ya da 587 (STARTTLS). İkisi de şifreli bağlantıdır.</summary>
    public int Port { get; set; } = 465;

    /// <summary>Posta kutusunun tam adresi, ör. noreply@ardayesilbas.com.tr.</summary>
    public string KullaniciAdi { get; set; } = "";

    public string Sifre { get; set; } = "";

    /// <summary>Gönderen adresi. Boşsa <see cref="KullaniciAdi"/> kullanılır.</summary>
    public string GonderenAdres { get; set; } = "";

    /// <summary>Gelen kutusunda görünen gönderen adı.</summary>
    public string GonderenAd { get; set; } = "DiyetBütçem";

    /// <summary>
    /// API'nin 10 dakikada en fazla gönderebileceği e-posta. Turkticaret'in kuralı: hafta içi gündüz 10 dakikada 50,
    /// akşam, gece ve hafta sonu 25; 3 kez aşılırsa gönderen IP 60 dakika engellenir. 20 her saatte güvenli.
    /// Pencere dolunca yeni kod istekleri birkaç dakika bekletilir.
    /// </summary>
    public int OnDakikadaEnFazla { get; set; } = 20;

    /// <summary>SMTP sunucusu yazılmış mı? Yazılmamışsa (yalnızca geliştirmede) kodlar konsola yazılır.</summary>
    public bool Tanimli => !string.IsNullOrWhiteSpace(Sunucu);

    public string Gonderen => string.IsNullOrWhiteSpace(GonderenAdres) ? KullaniciAdi : GonderenAdres;

    public void Dogrula(bool gelistirmeOrtami)
    {
        if (OnDakikadaEnFazla <= 0)
        {
            throw new InvalidOperationException("Eposta:OnDakikadaEnFazla sıfırdan büyük olmalı.");
        }

        if (!Tanimli)
        {
            if (gelistirmeOrtami)
            {
                return;
            }

            throw new InvalidOperationException(
                "Eposta:Sunucu boş. Sunucuda appsettings.Production.json dosyasına Eposta bölümünü ekle " +
                "(örneği appsettings.Production.ornek.json).");
        }

        if (string.IsNullOrWhiteSpace(KullaniciAdi) || string.IsNullOrWhiteSpace(Sifre))
        {
            throw new InvalidOperationException("Eposta bölümünde KullaniciAdi ve Sifre de dolu olmalı.");
        }

        if (Port is <= 0 or > 65535)
        {
            throw new InvalidOperationException("Eposta:Port geçerli bir port numarası olmalı (genelde 587 ya da 465).");
        }
    }
}
