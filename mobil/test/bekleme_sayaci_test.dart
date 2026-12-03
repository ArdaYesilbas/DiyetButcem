import 'package:diyetbutcem/yardimcilar/bekleme_sayaci.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bekleme mesajı kalan saniyeyi söyler', () {
    expect(
      bekleMesaji(42),
      'Çok fazla deneme yaptın. 42 saniye sonra tekrar deneyebilirsin.',
    );
  });

  test('süre butonda kısa yazılır', () {
    expect(sureYaz(42), '42 sn');
    expect(sureYaz(119), '119 sn');
    expect(sureYaz(120), '2 dk');
    expect(sureYaz(301), '6 dk');
    expect(sureYaz(7200), '2 sa');
  });

  test('sayaç başlayınca bekliyor, kapatılınca durur', () {
    var degisiklik = 0;
    final sayac = BeklemeSayaci(() => degisiklik++);

    expect(sayac.bekliyor, isFalse);
    sayac.baslat(3);
    expect(sayac.bekliyor, isTrue);
    expect(sayac.kalanSaniye, 3);
    expect(degisiklik, 1);
    sayac.kapat();
  });

  testWidgets('sayaç her saniye azalır ve sıfırda durur', (tester) async {
    final sayac = BeklemeSayaci(() {});
    sayac.baslat(2);

    await tester.pump(const Duration(seconds: 1));
    expect(sayac.kalanSaniye, 1);

    await tester.pump(const Duration(seconds: 1));
    expect(sayac.kalanSaniye, 0);
    expect(sayac.bekliyor, isFalse);

    // Süre bittikten sonra eksiye düşmez.
    await tester.pump(const Duration(seconds: 2));
    expect(sayac.kalanSaniye, 0);
  });
}
