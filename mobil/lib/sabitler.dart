// Uygulamanın her yerinde kullanılan sabit değerler.

/// API'nin taban adresi. Varsayılan olarak hem geliştirmede hem yayında sunucudaki API kullanılır;
/// böylece `flutter run` (ya da Android Studio'daki ▶) ek bir ayar olmadan çalışır.
///
/// Bilgisayarda `dotnet run` ile çalışan API'yi denemek için (emülatör bilgisayara 10.0.2.2 ile ulaşır):
/// `flutter run --dart-define=API_TABAN=http://10.0.2.2:5000`
const String apiTaban = String.fromEnvironment(
  'API_TABAN',
  defaultValue: 'https://api.ardayesilbas.com.tr',
);

/// Gizlilik politikası ve web'den hesap silme sayfası. Google Play'deki mağaza sayfasında da bu adresler yazılır;
/// geliştirirken bilgisayardaki API'ye bağlanılsa da sunucudaki sayfalar açılır.
const String gizlilikAdresi = 'https://api.ardayesilbas.com.tr/gizlilik';
const String hesapSilmeAdresi = 'https://api.ardayesilbas.com.tr/hesap-silme';

/// Bir isteğin yanıtı en fazla bu kadar beklenir.
const Duration istekZamanAsimi = Duration(seconds: 20);

/// Fotoğraftan liste okuma daha uzun sürer (sunucu yapay zekâyı en fazla 100 saniye bekler).
const Duration okumaZamanAsimi = Duration(seconds: 130);

/// Google ile giriş: Google Cloud'daki "Web application" türündeki OAuth istemcisinin kimliği. Gizli değildir;
/// sunucudaki appsettings.json'da da aynısı vardır. Telefon Google'dan bu istemci için kimlik belgesi alır.
const String googleWebIstemciKimligi = String.fromEnvironment(
  'GOOGLE_ISTEMCI',
  defaultValue: '431654950869-mc7kvkubbs05fm63p78h0911t22vufl7.apps.googleusercontent.com',
);
