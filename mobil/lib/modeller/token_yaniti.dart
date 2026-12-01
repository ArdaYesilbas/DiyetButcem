import 'package:diyetbutcem/modeller/kullanici.dart';

/// Kayıt, giriş ve oturum yenileme uçlarının yanıtı (API'deki TokenYaniti).
class TokenYaniti {
  const TokenYaniti({
    required this.accessToken,
    required this.accessTokenBitis,
    required this.refreshToken,
    required this.kullanici,
  });

  factory TokenYaniti.fromJson(Map<String, dynamic> json) {
    return TokenYaniti(
      accessToken: json['accessToken'] as String,
      accessTokenBitis: DateTime.parse(json['accessTokenBitis'] as String),
      refreshToken: json['refreshToken'] as String,
      kullanici: Kullanici.fromJson(json['kullanici'] as Map<String, dynamic>),
    );
  }

  /// Kısa ömürlü (60 dk) erişim token'ı; her istekte Authorization başlığına eklenir.
  final String accessToken;
  final DateTime accessTokenBitis;

  /// Uzun ömürlü (30 gün) token; erişim token'ının süresi dolunca yenisini almak için.
  final String refreshToken;
  final Kullanici kullanici;
}
