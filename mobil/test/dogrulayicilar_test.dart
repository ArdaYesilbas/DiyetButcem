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

  group('Doğrulama kodu', () {
    test('boş olamaz', () => expect(kodDogrula(''), 'Kod gerekli.'));
    test('6 rakam olmalı', () {
      expect(kodDogrula('12345'), 'Kod 6 haneli bir sayı olmalı.');
      expect(kodDogrula('12a456'), 'Kod 6 haneli bir sayı olmalı.');
      expect(kodDogrula('1234567'), 'Kod 6 haneli bir sayı olmalı.');
    });
    test('başı sıfır olan kod da geçer', () => expect(kodDogrula(' 012345 '), isNull));
  });

  group('Bütçe', () {
    test('boş bırakılabilir', () {
      expect(butceDogrula(''), isNull);
      expect(butceCoz('  '), isNull);
    });
    test('Türkçe ve noktalı yazım çözülür', () {
      expect(butceCoz('1500'), 1500);
      expect(butceCoz('1.500'), 1500);
      expect(butceCoz('1.500,50'), 1500.5);
      expect(butceCoz('1500,50'), 1500.5);
      expect(butceCoz('1500.5'), 1500.5);
      expect(butceCoz('2000 TL'), 2000);
      expect(butceCoz('₺750'), 750);
    });
    test('sayı olmayan reddedilir', () {
      expect(butceCoz('abc'), isNull);
      expect(butceCoz('NaN'), isNull);
      expect(butceDogrula('abc'), 'Bütçeyi sayı olarak yaz, ör. 1500.');
    });
    test('1 ile 1.000.000 arasında olmalı', () {
      expect(butceDogrula('0'), 'Bütçe 1 ile 1.000.000 TL arasında olmalı.');
      expect(butceDogrula('1000001'), 'Bütçe 1 ile 1.000.000 TL arasında olmalı.');
      expect(butceDogrula('1.000.000'), isNull);
      expect(butceDogrula('1'), isNull);
    });
  });
}
