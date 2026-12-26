import 'package:diyetbutcem/ekranlar/alisveris_sekmesi.dart';
import 'package:diyetbutcem/modeller/alisveris.dart';
import 'package:diyetbutcem/modeller/plan.dart';
import 'package:diyetbutcem/servisler/alisveris_isaretleri.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _listeJson({int gunSayisi = 7, int ilk = 1, int son = 7}) => {
      'diyetPlaniId': 3,
      'listeBaslik': '1. hafta',
      'baslangicTarihi': '2026-12-21',
      'gunSayisi': gunSayisi,
      'ilkGun': ilk,
      'sonGun': son,
      'toplamTutar': 412.5,
      'fiyatsizVar': true,
      'kalemler': [
        {
          'besinId': 1,
          'besinAd': 'Domates',
          'grup': 'Sebze',
          'planGrami': 1300,
          'miktar': 11,
          'birim': 'adet',
          'tutar': 110.72,
        },
        {
          'besinId': 2,
          'besinAd': 'Maydanoz',
          'grup': 'Sebze',
          'planGrami': 70,
          'miktar': 70,
          'birim': 'g',
          'tutar': null,
        },
        {
          'besinId': 3,
          'besinAd': 'Süt (yarım yağlı)',
          'grup': 'Süt ve yoğurt',
          'planGrami': 1443.8,
          'miktar': 1.4,
          'birim': 'L',
          'tutar': 80.5,
        },
      ],
    };

PlanOzet _plan(int gunSayisi) => PlanOzet(
      diyetPlaniId: 3,
      diyetListesiId: 2,
      listeBaslik: '1. hafta',
      baslangicTarihi: DateTime(2026, 12, 21),
      gunSayisi: gunSayisi,
      butce: 1000,
      tahminiMaliyet: 400,
    );

void main() {
  test('Alışveriş listesi API yanıtından okunur ve gruplanır', () {
    final liste = AlisverisListesi.fromJson(_listeJson());

    expect(liste.kalemler, hasLength(3));
    expect(liste.gruplar.map((g) => g.key), ['Sebze', 'Süt ve yoğurt']);
    expect(liste.gruplar.first.value.map((k) => k.besinAd), ['Domates', 'Maydanoz']);
    expect(liste.kalemler[0].miktarMetni, '11 adet');
    expect(liste.kalemler[1].tutar, isNull);
    expect(liste.kalemler[2].miktarMetni, '1,4 L');
    expect(liste.ilkTarih, DateTime(2026, 12, 21));
    expect(liste.sonTarih, DateTime(2026, 12, 27));
    expect(haftaSayisi(7), 1);
    expect(haftaSayisi(30), 5);
    expect(isaretAnahtari(3, null), 'alisveris_3_tum');
    expect(isaretAnahtari(3, 2), 'alisveris_3_2');
  });

  testWidgets('Alışveriş sekmesi listeyi gösterir; işaretler telefonda saklanır', (tester) async {
    final isaretler = BellektekiIsaretler();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AlisverisSekmesi(
            planlariGetir: () async => [_plan(7)],
            listeGetir: (planId, hafta) async => AlisverisListesi.fromJson(_listeJson()),
            isaretler: isaretler,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1. hafta · 7 gün'), findsOneWidget);
    expect(find.text('Tahmini tutar 412,50 ₺'), findsOneWidget);
    expect(find.text('Domates'), findsOneWidget);
    expect(find.text('11 adet'), findsOneWidget);
    expect(find.text('fiyat yok'), findsOneWidget);
    expect(find.text('0 / 3 alındı'), findsOneWidget);
    // 7 günlük planda hafta seçimi yok.
    expect(find.text('Bütün plan'), findsNothing);

    await tester.tap(find.text('Domates'));
    await tester.pump();
    expect(find.text('1 / 3 alındı'), findsOneWidget);
    expect(isaretler.kayitlar['alisveris_3_tum'], {1});

    await tester.tap(find.text('Domates'));
    await tester.pump();
    expect(find.text('0 / 3 alındı'), findsOneWidget);
    expect(isaretler.kayitlar.containsKey('alisveris_3_tum'), isFalse);
  });

  testWidgets('30 günlük planda hafta seçilir; o haftanın listesi istenir', (tester) async {
    final istenenler = <int?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AlisverisSekmesi(
            planlariGetir: () async => [_plan(30)],
            listeGetir: (planId, hafta) async {
              istenenler.add(hafta);
              return AlisverisListesi.fromJson(_listeJson(
                gunSayisi: 30,
                ilk: hafta == null ? 1 : (hafta - 1) * 7 + 1,
                son: hafta == null ? 30 : hafta * 7,
              ));
            },
            isaretler: BellektekiIsaretler(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bütün plan'), findsOneWidget);
    expect(find.text('1-30. günler · 21 Ara – 19 Oca'), findsOneWidget);

    await tester.tap(find.text('2. hafta'));
    await tester.pumpAndSettle();

    expect(istenenler, [null, 2]);
    expect(find.text('8-14. günler · 28 Ara – 3 Oca'), findsOneWidget);
  });

  testWidgets('Plan yoksa alışveriş sekmesi önce plan oluşturmayı söyler', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AlisverisSekmesi(
            planlariGetir: () async => const <PlanOzet>[],
            listeGetir: (planId, hafta) async => throw StateError('Plan yokken liste istenmemeli.'),
            isaretler: BellektekiIsaretler(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Önce Planım sekmesinden'), findsOneWidget);
  });
}
