import 'package:diyetbutcem/ekranlar/sevmediklerim_ekrani.dart';
import 'package:diyetbutcem/modeller/besin.dart';
import 'package:diyetbutcem/modeller/profil.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Besin _besin(int id, String ad, int grupId, String grup) => Besin(
      besinId: id,
      ad: ad,
      besinGrubuId: grupId,
      grup: grup,
      kcal100: 0,
      protein100: 0,
      yag100: 0,
      karb100: 0,
      ketoUygun: false,
      vejetaryen: true,
      vegan: true,
      alerjenler: const [],
      olculer: const [],
      fiyat: null,
      kaynak: null,
    );

void main() {
  final besinler = [
    _besin(1, 'Brokoli', 6, 'Sebze'),
    _besin(2, 'Çilek', 7, 'Meyve'),
    _besin(3, 'Süt (tam yağlı)', 2, 'Süt ve yoğurt'),
  ];
  const profil = Profil(
    adSoyad: 'Arda Yeşilbaş',
    email: 'arda@ornek.com',
    butce: null,
    donem: 'Hafta',
    alerjiOnayi: false,
    alerjenler: [],
    sevmedikler: [BesinOzet(besinId: 1, ad: 'Brokoli', grup: 'Sebze')],
  );

  testWidgets('Arama harf farkı gözetmez; seçilen besin çip olur, çipten çıkarılır', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: SevmediklerimEkrani(profil: profil, besinleriGetir: () async => besinler)),
    );
    await tester.pumpAndSettle();

    // Profildeki Brokoli hem çipte hem listede seçili görünür.
    expect(find.text('Kaydet (1)'), findsOneWidget);
    expect(find.text('Brokoli'), findsNWidgets(2));
    expect(find.text('3 besin'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'CILEK');
    await tester.pump();
    expect(find.text('Çilek'), findsOneWidget);
    expect(find.text('Süt (tam yağlı)'), findsNothing);
    expect(find.text('1 sonuç'), findsOneWidget);
    // Arama Brokoli'yi listeden gizler; çipi durur.
    expect(find.text('Brokoli'), findsOneWidget);

    await tester.tap(find.text('Çilek'));
    await tester.pump();
    expect(find.text('Kaydet (2)'), findsOneWidget);
    expect(find.text('Çilek'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Listeden çıkar').first);
    await tester.pump();
    expect(find.text('Kaydet (1)'), findsOneWidget);
  });

  testWidgets('Çipe dokununca besin kesin olur; kaydederken kesinler ayrıca gider', (tester) async {
    List<int>? kaydedilen;
    List<int>? kaydedilenKesin;
    // Ekran kaydedince kapanır (Navigator.pop); altında bir ekran olsun diye düğmeyle açılır.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<Profil>(
                  builder: (_) => SevmediklerimEkrani(
                    profil: profil,
                    besinleriGetir: () async => besinler,
                    kaydet: (idler, kesinler) async {
                      kaydedilen = idler;
                      kaydedilenKesin = kesinler;
                      return profil;
                    },
                  ),
                ),
              ),
              child: const Text('Aç'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.block), findsNothing);
    await tester.tap(find.widgetWithText(InputChip, 'Brokoli'));
    await tester.pump();
    expect(find.byIcon(Icons.block), findsOneWidget);

    await tester.tap(find.text('Kaydet (1)'));
    await tester.pumpAndSettle();
    expect(kaydedilen, [1]);
    expect(kaydedilenKesin, [1]);
    expect(find.text('Aç'), findsOneWidget);
  });

  testWidgets('Grup süzgeci yalnızca o gruptaki besinleri gösterir', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: SevmediklerimEkrani(profil: profil, besinleriGetir: () async => besinler)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Meyve'));
    await tester.pump();

    expect(find.text('1 besin'), findsOneWidget);
    expect(find.widgetWithText(CheckboxListTile, 'Çilek'), findsOneWidget);
    expect(find.widgetWithText(CheckboxListTile, 'Süt (tam yağlı)'), findsNothing);
    expect(find.widgetWithText(CheckboxListTile, 'Brokoli'), findsNothing);
  });
}
