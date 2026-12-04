import 'package:diyetbutcem/yardimcilar/arama.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('aramaMetni', () {
    test('Türkçe harfleri ve büyük harfleri sadeleştirir', () {
      expect(aramaMetni('Çilek'), 'cilek');
      expect(aramaMetni('ÇİLEK'), 'cilek');
      expect(aramaMetni('Ispanak'), 'ispanak');
      expect(aramaMetni('ıspanak'), 'ispanak');
      expect(aramaMetni('Şeftali Üzüm Göğüs'), 'seftali uzum gogus');
    });

    test('baştaki, sondaki ve arka arkaya boşlukları siler', () {
      expect(aramaMetni('  Süt   (yarım\tyağlı)  '), 'sut (yarim yagli)');
      expect(aramaMetni('   '), '');
    });
  });

  group('aramaSirasi', () {
    int sira(String ad, String aranan) => aramaSirasi(aramaMetni(ad), aramaMetni(aranan));

    test('adın başı 0, bir sözcüğün başı 1, içi 2, yoksa -1', () {
      expect(sira('Çilek', 'cil'), 0);
      expect(sira('Kuru fasulye', 'fas'), 1);
      expect(sira('Süt (tam yağlı)', 'tam'), 1);
      expect(sira('Ayçiçek yağı', 'cicek'), 2);
      expect(sira('Brokoli', 'elma'), -1);
    });

    test('ilk geçiş sözcüğün içindeyse sonraki sözcük başı yine bulunur', () {
      // "la" önce "salatalık"ın içinde geçer, sonra "lahana"nın başında.
      expect(sira('Salatalık lahana', 'la'), 1);
      expect(sira('Kabak çekirdeği', 'cek'), 1);
    });
  });
}
