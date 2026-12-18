import 'package:diyetbutcem/sabitler.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Telefonda Google hesabı seçtirip Google'dan kimlik belgesi (ID token) alır. Belge sunucuya gider;
/// sunucu Google'ın anahtarlarıyla doğrular ve kendi oturumunu açar.
class GoogleGirisi {
  GoogleGirisi._();

  static Future<void>? _hazirlik;

  /// google_sign_in kullanılmadan önce bir kez hazırlanmalı. Hazırlık hata verirse bir sonraki denemede
  /// yeniden denenir.
  static Future<void> _hazirla() {
    return _hazirlik ??= GoogleSignIn.instance
        .initialize(serverClientId: googleWebIstemciKimligi)
        .catchError((Object hata, StackTrace iz) {
      _hazirlik = null;
      Error.throwWithStackTrace(hata, iz);
    });
  }

  /// Hesap seçme penceresini açar. Kullanıcı vazgeçerse null döner; başka bir sorun olursa [ApiHatasi].
  static Future<String?> kimlikBelgesiAl() async {
    try {
      await _hazirla();
      final hesap = await GoogleSignIn.instance.authenticate();
      final belge = hesap.authentication.idToken;
      if (belge == null) {
        throw const ApiHatasi('Google kimlik bilgisini vermedi. Tekrar dene.');
      }
      return belge;
    } on GoogleSignInException catch (hata) {
      switch (hata.code) {
        case GoogleSignInExceptionCode.canceled:
        case GoogleSignInExceptionCode.interrupted:
          return null;
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          throw const ApiHatasi('Google ile giriş ayarlarında bir sorun var. E-posta ve şifreyle devam et.');
        case GoogleSignInExceptionCode.uiUnavailable:
          throw const ApiHatasi('Google hesap seçimi açılamadı. Telefonda bir Google hesabı açık mı bak.');
        default:
          throw const ApiHatasi('Google ile giriş yapılamadı. Tekrar dene.');
      }
    }
  }

  /// Çıkışta Google'daki seçim de unutulur; bir sonraki girişte hesap yeniden sorulur.
  static Future<void> cikis() async {
    try {
      await _hazirla();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Google tarafında çıkış yapılamasa da uygulamadaki oturum kapanmıştır.
    }
  }
}
