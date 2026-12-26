import 'package:diyetbutcem/ekranlar/profil_sekmesi.dart';
import 'package:diyetbutcem/modeller/kullanici.dart';
import 'package:diyetbutcem/modeller/profil.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const kullanici = Kullanici(
    kullaniciId: 1,
    adSoyad: 'Arda Yeşilbaş',
    email: 'arda@ornek.com',
    rol: 'Uye',
    epostaDogrulandi: true,
  );
  const profil = Profil(
    adSoyad: 'Arda Yeşilbaş',
    email: 'arda@ornek.com',
    butce: null,
    donem: 'Hafta',
    alerjiOnayi: false,
    alerjenler: [],
    sevmedikler: [],
  );

  testWidgets('Hesap silme onay ister; onaylanınca hesap silinir, giriş ekranı açılır', (tester) async {
    var silindi = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfilSekmesi(
            kullanici: kullanici,
            adSoyadDegisti: (_) {},
            profilGetir: () async => profil,
            hesabiSil: () async => silindi = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Hesabımı sil'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Gizlilik politikası'), findsOneWidget);
    await tester.tap(find.text('Hesabımı sil'));
    await tester.pumpAndSettle();

    expect(find.text('Hesabın silinsin mi?'), findsOneWidget);
    final silDugmesi = find.widgetWithText(FilledButton, 'Hesabımı sil');
    // Kutu işaretlenmeden silme düğmesi kapalı.
    expect(tester.widget<FilledButton>(silDugmesi).onPressed, isNull);

    await tester.tap(find.text('Anladım, hepsi silinsin'));
    await tester.pump();
    expect(tester.widget<FilledButton>(silDugmesi).onPressed, isNotNull);

    await tester.tap(silDugmesi);
    await tester.pumpAndSettle();

    expect(silindi, isTrue);
    expect(find.text('Giriş yap'), findsOneWidget);
    expect(find.text('Hesabın ve bütün verilerin silindi.'), findsOneWidget);

    // Bildirim zamanlayıcısı ekran kapanınca durur.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Hesap silmeden vazgeçilirse hiçbir şey silinmez', (tester) async {
    var silindi = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfilSekmesi(
            kullanici: kullanici,
            adSoyadDegisti: (_) {},
            profilGetir: () async => profil,
            hesabiSil: () async => silindi = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Hesabımı sil'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Hesabımı sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();

    expect(silindi, isFalse);
    expect(find.text('Hesabın silinsin mi?'), findsNothing);
    expect(find.text('Hesabımı sil'), findsOneWidget);
  });
}
