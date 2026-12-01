import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Token'ları telefonun şifreli deposunda (Android Keystore) saklar.
/// Düz dosyaya ya da SharedPreferences'a yazılmaz.
class TokenDeposu {
  static final FlutterSecureStorage _depo = FlutterSecureStorage();
  static const String _erisimAnahtari = 'erisim_token';
  static const String _yenilemeAnahtari = 'yenileme_token';

  Future<void> kaydet(String erisimTokeni, String yenilemeTokeni) async {
    await _depo.write(key: _erisimAnahtari, value: erisimTokeni);
    await _depo.write(key: _yenilemeAnahtari, value: yenilemeTokeni);
  }

  Future<String?> erisimTokeni() => _depo.read(key: _erisimAnahtari);

  Future<String?> yenilemeTokeni() => _depo.read(key: _yenilemeAnahtari);

  Future<void> temizle() async {
    await _depo.delete(key: _erisimAnahtari);
    await _depo.delete(key: _yenilemeAnahtari);
  }
}
