import 'package:diyetbutcem/modeller/kullanici.dart';
import 'package:diyetbutcem/modeller/token_yaniti.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/token_deposu.dart';

/// Kayıt, giriş, oturum kontrolü ve çıkış işlemleri.
class KimlikServisi {
  final ApiIstemci _api = ApiIstemci.ornek;
  final TokenDeposu _depo = TokenDeposu();

  Future<Kullanici> kayitOl({
    required String adSoyad,
    required String email,
    required String sifre,
  }) async {
    final veri = await _api.post(
      '/api/auth/kayit',
      govde: {'adSoyad': adSoyad, 'email': email, 'sifre': sifre},
      yetkili: false,
    );
    return _oturumuKaydet(veri);
  }

  Future<Kullanici> girisYap({required String email, required String sifre}) async {
    final veri = await _api.post(
      '/api/auth/login',
      govde: {'email': email, 'sifre': sifre},
      yetkili: false,
    );
    return _oturumuKaydet(veri);
  }

  /// Telefonda geçerli bir oturum varsa kullanıcıyı, yoksa null döner.
  /// Sunucuya ulaşılamazsa [ApiHatasi] fırlatır; açılış ekranı "Tekrar dene" gösterir.
  Future<Kullanici?> mevcutKullanici() async {
    if (await _depo.yenilemeTokeni() == null) return null;

    try {
      final veri = await _api.get('/api/auth/me');
      return Kullanici.fromJson(veri as Map<String, dynamic>);
    } on ApiHatasi catch (hata) {
      if (hata.oturumYok) {
        await _depo.temizle();
        return null;
      }
      rethrow;
    }
  }

  Future<void> cikisYap() async {
    final refreshToken = await _depo.yenilemeTokeni();
    await _depo.temizle();
    if (refreshToken == null) return;

    try {
      await _api.post(
        '/api/auth/cikis',
        govde: {'refreshToken': refreshToken},
        yetkili: false,
      );
    } on ApiHatasi {
      // Sunucuya ulaşılamasa da telefondaki oturum silindi; token zamanla geçersizleşir.
    }
  }

  Future<Kullanici> _oturumuKaydet(dynamic veri) async {
    final yanit = TokenYaniti.fromJson(veri as Map<String, dynamic>);
    await _depo.kaydet(yanit.accessToken, yanit.refreshToken);
    return yanit.kullanici;
  }
}
