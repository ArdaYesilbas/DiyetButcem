import 'package:diyetbutcem/modeller/plan.dart';
import 'package:diyetbutcem/servisler/plan_servisi.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _kalem(int id, int gun, String ogun, String ad, double maliyet,
        {bool fiyatVar = true, String? neden, String? asil, int sira = 0}) =>
    {
      'planKalemiId': id,
      'gunNo': gun,
      'ogun': ogun,
      'besinId': id,
      'besinAd': ad,
      'gram': 100,
      'maliyet': maliyet,
      'fiyatVar': fiyatVar,
      'degisimNedeni': neden,
      'asilBesinAd': asil,
      'hamMetin': '100 g $ad',
      'sira': sira,
    };

void main() {
  test('Plan API yanıtından okunur; günler öğün sırasıyla gruplanır', () {
    final plan = Plan.fromJson({
      'diyetPlaniId': 3,
      'diyetListesiId': 2,
      'listeBaslik': '1. hafta',
      'baslangicTarihi': '2026-12-18',
      'gunSayisi': 7,
      'butce': 1000,
      'tahminiMaliyet': 812.4,
      'olusturmaTarihi': '2026-12-18T11:00:00',
      'kalemler': [
        _kalem(1, 1, 'aksam', 'Hamsi', 60, neden: 'Butce', asil: 'Somon', sira: 4),
        _kalem(2, 1, 'kahvalti', 'Yumurta', 14, sira: 0),
        _kalem(3, 1, 'kahvalti', 'Çökelek', 0, fiyatVar: false, sira: 1),
        _kalem(4, 2, 'ogle', 'Tavuk göğsü', 49.35, sira: 2),
      ],
      'uyarilar': ['Fiyatı bilinmeyen 1 besin maliyete katılmadı: Çökelek.'],
    });

    expect(plan.id, 3);
    expect(plan.ozet.baslangicTarihi, DateTime(2026, 12, 18));
    expect(plan.uyarilar, hasLength(1));

    final gun1 = plan.gununOgunleri(1);
    expect(gun1.map((e) => e.key), ['kahvalti', 'aksam']);
    expect(gun1.first.value.map((k) => k.besinAd), ['Yumurta', 'Çökelek']);
    expect(gun1.last.value.single.degisti, isTrue);
    expect(plan.gunMaliyeti(1), 74);
    expect(plan.gunMaliyeti(2), 49.35);
    expect(plan.fiyatsizBesinler, ['Çökelek']);
    expect(degisimMetni('Butce'), 'Bütçe için değişti');
  });

  test('Liste olarak gelen planda uyarı alanı yoksa boş sayılır', () {
    final plan = Plan.fromJson({
      'diyetPlaniId': 1,
      'diyetListesiId': 1,
      'listeBaslik': 'L',
      'baslangicTarihi': '2026-12-01',
      'gunSayisi': 30,
      'butce': 4285.71,
      'tahminiMaliyet': 0,
      'olusturmaTarihi': '2026-12-01T08:00:00',
      'kalemler': <dynamic>[],
    });
    expect(plan.uyarilar, isEmpty);
    expect(plan.gununOgunleri(1), isEmpty);
  });

  test('İstek anahtarı GUID biçiminde ve her seferinde farklı', () {
    final a = PlanServisi.yeniIstekAnahtari();
    final b = PlanServisi.yeniIstekAnahtari();
    expect(a, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    expect(a, isNot(b));
  });
}
