import 'package:diyetbutcem/ekranlar/kalem_degistir_sayfasi.dart';
import 'package:diyetbutcem/modeller/plan.dart';
import 'package:diyetbutcem/servisler/plan_servisi.dart';
import 'package:flutter/material.dart';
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

const Map<String, dynamic> _secenekler = {
  'planKalemiId': 9,
  'besinId': 4,
  'besinAd': 'Kepekli ekmek',
  'gram': 50,
  'maliyet': 5.56,
  'fiyatVar': true,
  'asilBesinAd': 'Tam buğday ekmeği',
  'ayniKalemSayisi': 7,
  'secenekler': [
    {'besinId': 3, 'besinAd': 'Tam buğday ekmeği', 'gram': 50, 'maliyet': 12.61, 'listedekiBesin': true, 'ayniTur': true},
    {'besinId': 5, 'besinAd': 'Yulaf ekmeği', 'gram': 50, 'maliyet': null, 'listedekiBesin': false, 'ayniTur': true},
  ],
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

  test('Kalem seçenekleri API yanıtından okunur', () {
    final s = KalemSecenekleri.fromJson(_secenekler);
    expect(s.planKalemiId, 9);
    expect(s.asilBesinAd, 'Tam buğday ekmeği');
    expect(s.ayniKalemSayisi, 7);
    expect(s.secenekler, hasLength(2));
    expect(s.secenekler.first.listedekiBesin, isTrue);
    expect(s.secenekler.last.maliyet, isNull);
    expect(degisimMetni('Kullanici'), 'Senin seçimin');
  });

  testWidgets('Sevmiyorum düğmesi besini sevmediklere ekler, yerine en uygun seçeneği koyar', (tester) async {
    final gonderilen = <(int, bool, bool)>[];
    final sonuc = await _degistirmeSayfasiniAc(tester, gonderilen);

    expect(find.text('Kepekli ekmek yerine ne gelsin?'), findsOneWidget);
    expect(find.text('Tam buğday ekmeği'), findsOneWidget);
    expect(find.text('50 g · listedeki besin'), findsOneWidget);
    expect(find.text('Bütün günlerde değiştir'), findsOneWidget);
    expect(find.textContaining('Yerine Tam buğday ekmeği gelir.'), findsOneWidget);

    await tester.tap(find.text('Sevmiyorum, yerine en uygununu koy'));
    await tester.pumpAndSettle();

    // En uygun seçenek (listedeki besin) bütün günlerde konur, eski besin sevmediklere eklenir.
    expect(gonderilen, [(3, true, true)]);
    expect(sonuc.deger?.yeniBesinAd, 'Tam buğday ekmeği');
    expect(sonuc.deger?.gunSayisi, 7);
    expect(sonuc.deger?.sevmediklereEklendi, isTrue);
    expect(sonuc.deger?.plan.ozet.tahminiMaliyet, 520.4);
    expect(find.text('Kepekli ekmek yerine ne gelsin?'), findsNothing);
  });

  testWidgets('Değiştirme sayfasında seçenek elle seçilir; yalnızca o gün değişebilir', (tester) async {
    final gonderilen = <(int, bool, bool)>[];
    final sonuc = await _degistirmeSayfasiniAc(tester, gonderilen);

    await tester.tap(find.text('Bütün günlerde değiştir'));
    await tester.pump();
    await tester.tap(find.text('Yulaf ekmeği'));
    await tester.pumpAndSettle();

    expect(gonderilen, [(5, false, false)]);
    expect(sonuc.deger?.yeniBesinAd, 'Yulaf ekmeği');
    expect(sonuc.deger?.gunSayisi, 1);
    expect(sonuc.deger?.sevmediklereEklendi, isFalse);
  });
}

/// Sonucu testten okumak için kutu (alt sayfa kapandıktan sonra dolar).
class _Kutu<T> {
  T? deger;
}

/// Kepekli ekmek kalemi için değiştirme sayfasını açar; gönderilen değişiklikler [gonderilen]'e yazılır.
Future<_Kutu<KalemDegisimSonucu>> _degistirmeSayfasiniAc(
  WidgetTester tester,
  List<(int, bool, bool)> gonderilen,
) async {
  final sonuc = _Kutu<KalemDegisimSonucu>();
  final kalem = PlanKalemi.fromJson(
    _kalem(9, 1, 'kahvalti', 'Kepekli ekmek', 5.56, neden: 'Butce', asil: 'Tam buğday ekmeği'),
  );
  final yeniPlan = Plan.fromJson({
    'diyetPlaniId': 3,
    'diyetListesiId': 2,
    'listeBaslik': '1. hafta',
    'baslangicTarihi': '2026-12-21',
    'gunSayisi': 7,
    'butce': 1000,
    'tahminiMaliyet': 520.4,
    'olusturmaTarihi': '2026-12-21T10:00:00',
    'kalemler': <dynamic>[],
  });

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              sonuc.deger = await showModalBottomSheet<KalemDegisimSonucu>(
                context: context,
                isScrollControlled: true,
                builder: (_) => KalemDegistirSayfasi(
                  planId: 3,
                  kalem: kalem,
                  seceneklerGetir: () async => KalemSecenekleri.fromJson(_secenekler),
                  degistir: (besinId, tumGunler, sevmediklereEkle) async {
                    gonderilen.add((besinId, tumGunler, sevmediklereEkle));
                    return yeniPlan;
                  },
                ),
              );
            },
            child: const Text('Aç'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Aç'));
  await tester.pumpAndSettle();
  return sonuc;
}
