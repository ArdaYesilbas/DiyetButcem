import 'package:diyetbutcem/modeller/besin.dart';
import 'package:diyetbutcem/modeller/profil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Besin API yanıtından okunur, gram fiyatı hesaplanır', () {
    final besin = Besin.fromJson({
      'besinId': 7,
      'ad': 'Muz',
      'besinGrubuId': 7,
      'grup': 'Meyve',
      'kcal100': 89.0,
      'protein100': 1.1,
      'yag100': 0.3,
      'karb100': 20.2,
      'ketoUygun': false,
      'vejetaryen': true,
      'vegan': true,
      'alerjenler': <dynamic>[],
      'olculer': [
        {'birim': '1 adet (orta)', 'gram': 118.0},
      ],
      'fiyat': {'paketFiyat': 102.5, 'paketGram': 640.0, 'fiyat100Gram': 16.02, 'tarih': '2026-12-04'},
      'kaynak': 'USDA SR28 #09040',
    });

    expect(besin.ad, 'Muz');
    expect(besin.olculer.single.gram, 118);
    expect(besin.fiyat!.tarih, DateTime(2026, 12, 4));
    // 1 orta boy muz (118 g yenilebilir): 102,50 / 640 * 118 = 18,90 TL
    expect(besin.fiyat!.gramFiyati(118), closeTo(18.90, 0.01));
    expect(besin.ozet.grup, 'Meyve');
  });

  test('Fiyatı olmayan besinde fiyat null', () {
    final besin = Besin.fromJson({
      'besinId': 1,
      'ad': 'Roka',
      'besinGrubuId': 6,
      'grup': 'Sebze',
      'kcal100': 25,
      'protein100': 2.6,
      'yag100': 0.7,
      'karb100': 2.1,
      'ketoUygun': true,
      'vejetaryen': true,
      'vegan': true,
      'alerjenler': <dynamic>[],
      'olculer': <dynamic>[],
      'fiyat': null,
      'kaynak': null,
    });

    expect(besin.fiyat, isNull);
    expect(besin.kcal100, 25.0);
  });

  test('Profil sevmediği besinlerle okunur; alan yoksa liste boş', () {
    final temel = {
      'adSoyad': 'Arda Yeşilbaş',
      'email': 'arda@ornek.com',
      'butce': 1500,
      'donem': 'Hafta',
      'alerjiOnayi': false,
      'alerjenler': <dynamic>[],
    };

    final profil = Profil.fromJson({
      ...temel,
      'sevmedikler': [
        {'besinId': 3, 'ad': 'Brokoli', 'grup': 'Sebze'},
      ],
    });
    expect(profil.sevmedikler.single.ad, 'Brokoli');

    expect(Profil.fromJson(temel).sevmedikler, isEmpty);
  });
}
