import 'package:diyetbutcem/yardimcilar/dogrulayicilar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('E-posta', () {
    test('boş olamaz', () => expect(epostaDogrula('  '), 'E-posta gerekli.'));
    test('biçimi kontrol edilir', () {
      expect(epostaDogrula('arda'), 'Geçerli bir e-posta yaz.');
      expect(epostaDogrula('arda@ornek'), 'Geçerli bir e-posta yaz.');
    });
    test('doğru adres geçer', () => expect(epostaDogrula(' arda@ornek.com '), isNull));
  });

  group('Şifre', () {
    test('boş olamaz', () => expect(sifreDogrula(''), 'Şifre gerekli.'));
    test('7 karakter yetmez', () => expect(sifreDogrula('1234567'), 'Şifre en az 8 karakter olmalı.'));
    test('8 karakter geçer', () => expect(sifreDogrula('12345678'), isNull));
  });

  group('Ad soyad', () {
    test('boş olamaz', () => expect(adSoyadDogrula(''), 'Ad soyad gerekli.'));
    test('tek harf olmaz', () {
      expect(adSoyadDogrula('A'), 'Ad soyad 2 ile 100 karakter arasında olmalı.');
    });
    test('normal ad geçer', () => expect(adSoyadDogrula('Arda Yeşilbaş'), isNull));
  });
}
