// Uygulamanın her yerinde kullanılan sabit değerler.
import 'package:flutter/foundation.dart';

/// API'nin taban adresi.
///
/// - Yayın (release) derlemesi: sunucudaki API.
/// - Geliştirme (debug): bilgisayardaki API. Emülatör bilgisayarın kendisine `10.0.2.2`
///   adresiyle ulaşır; API'yi `dotnet run` ile başlattıysan bu yeterli.
///
/// Debug'da sunucudaki API'yi denemek için:
/// `flutter run --dart-define=API_TABAN=https://api.ardayesilbas.com.tr`
const String apiTaban = String.fromEnvironment(
  'API_TABAN',
  defaultValue: kReleaseMode ? 'https://api.ardayesilbas.com.tr' : 'http://10.0.2.2:5000',
);

/// Bir isteğin yanıtı en fazla bu kadar beklenir.
const Duration istekZamanAsimi = Duration(seconds: 20);
