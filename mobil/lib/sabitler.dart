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

/// Bir isteğin yanıtı en fazla bu kadar beklenir.
const Duration istekZamanAsimi = Duration(seconds: 20);
