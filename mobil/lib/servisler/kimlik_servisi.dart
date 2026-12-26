import 'package:diyetbutcem/modeller/kullanici.dart';
import 'package:diyetbutcem/modeller/token_yaniti.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/google_girisi.dart';
import 'package:diyetbutcem/servisler/token_deposu.dart';

/// Kayıt, giriş (e-posta ya da Google), oturum kontrolü, çıkış, e-posta doğrulama ve şifre sıfırlama işlemleri.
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

  /// Google hesabıyla giriş ya da kayıt. Kullanıcı hesap seçmekten vazgeçerse null döner.
  /// Google e-postayı doğruladığı için doğrulama kodu gerekmez.
  Future<Kullanici?> googleIleGiris() async {
    final belge = await GoogleGirisi.kimlikBelgesiAl();
    if (belge == null) return null;
    final veri = await _api.post('/api/auth/google', govde: {'idToken': belge}, yetkili: false);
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

  /// E-posta doğrulama kodunu (yeniden) gönderir. 60 saniye dolmadan istenirse
  /// [ApiHatasi.bekleSaniye] dolu gelir.
  Future<void> dogrulamaKoduGonder() async {
    await _api.post('/api/auth/dogrulama-kodu-gonder');
  }

  /// Kodu doğrular. Doğruysa sunucu yeni token'lar verir (e-posta doğrulandı bilgisiyle).
  Future<Kullanici> epostaDogrula(String kod) async {
    final veri = await _api.post('/api/auth/eposta-dogrula', govde: {'kod': kod});
    return _oturumuKaydet(veri);
  }

  /// "Şifremi unuttum": e-posta kayıtlıysa kod gider. Sunucu her durumda aynı yanıtı verir.
  Future<void> sifreSifirlamaKoduIste(String email) async {
    await _api.post(
      '/api/auth/sifre-sifirlama-kodu',
      govde: {'email': email},
      yetkili: false,
    );
  }

  /// Kodla yeni şifre belirler ve oturum açar. Diğer telefonlardaki oturumlar kapanır.
  Future<Kullanici> sifreSifirla({
    required String email,
    required String kod,
    required String yeniSifre,
  }) async {
    final veri = await _api.post(
      '/api/auth/sifre-sifirla',
      govde: {'email': email, 'kod': kod, 'yeniSifre': yeniSifre},
      yetkili: false,
    );
    return _oturumuKaydet(veri);
  }

  Future<void> cikisYap() async {
    final refreshToken = await _depo.yenilemeTokeni();
    await _depo.temizle();
    await GoogleGirisi.cikis();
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

  /// Hesabı ve bütün verileri (listeler, planlar, tercihler) sunucuda kalıcı olarak siler; telefondaki oturum da
  /// silinir. Hesap zaten silinmişse (401) de telefondaki oturum silinir ve [ApiHatasi] fırlatılır.
  Future<void> hesabiSil() async {
    try {
      await _api.delete('/api/auth/hesap');
    } on ApiHatasi catch (hata) {
      if (hata.oturumYok) await _oturumuTemizle();
      rethrow;
    }
    await _oturumuTemizle();
  }

  Future<void> _oturumuTemizle() async {
    await _depo.temizle();
    await GoogleGirisi.cikis();
  }

  Future<Kullanici> _oturumuKaydet(dynamic veri) async {
    final yanit = TokenYaniti.fromJson(veri as Map<String, dynamic>);
    await _depo.kaydet(yanit.accessToken, yanit.refreshToken);
    return yanit.kullanici;
  }
}
