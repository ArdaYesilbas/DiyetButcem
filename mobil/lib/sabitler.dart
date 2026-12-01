// Uygulamanın her yerinde kullanılan sabit değerler.

/// API'nin taban adresi.
///
/// Emülatör bilgisayarın kendisine `10.0.2.2` adresiyle ulaşır. API'yi bilgisayarında
/// `dotnet run` ile başlattıysan varsayılan değer yeterli.
///
/// Sunucudaki API'yi denemek için:
/// `flutter run --dart-define=API_TABAN=https://api.alanadin.com`
const String apiTaban = String.fromEnvironment(
  'API_TABAN',
  defaultValue: 'http://10.0.2.2:5000',
);

/// Bir isteğin yanıtı en fazla bu kadar beklenir.
const Duration istekZamanAsimi = Duration(seconds: 20);
