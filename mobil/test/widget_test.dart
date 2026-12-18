import 'package:diyetbutcem/ekranlar/dogrulama_ekrani.dart';
import 'package:diyetbutcem/ekranlar/giris_ekrani.dart';
import 'package:diyetbutcem/modeller/kullanici.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Giriş ekranı boş formu göndermez, uyarı gösterir', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: GirisEkrani()));

    expect(find.text('DiyetBütçem'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));

    await tester.tap(find.text('Giriş yap'));
    await tester.pump();

    expect(find.text('E-posta gerekli.'), findsOneWidget);
    expect(find.text('Şifre gerekli.'), findsOneWidget);
  });

  testWidgets('Giriş ekranından kayıt ekranına geçilir', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: GirisEkrani()));

    // Google düğmesiyle ekran uzadı: bağlantı görünür olsun diye kaydırılır.
    await tester.ensureVisible(find.text('Hesabın yok mu? Kayıt ol'));
    await tester.tap(find.text('Hesabın yok mu? Kayıt ol'));
    await tester.pumpAndSettle();

    expect(find.text('Hesap oluştur'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(4));
  });

  testWidgets('Şifremi unuttum ekranına geçilir, yazılan e-posta taşınır', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: GirisEkrani()));

    await tester.enterText(find.byType(TextFormField).first, 'arda@ornek.com');
    await tester.tap(find.text('Şifremi unuttum'));
    await tester.pumpAndSettle();

    // Yeni ekranın başlığı; giriş ekranı arkada kaldığı için sayılmaz.
    expect(find.text('Şifremi unuttum'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.text('arda@ornek.com'), findsOneWidget);
    expect(find.text('Kod gönder'), findsOneWidget);
  });

  testWidgets('Doğrulama ekranı boş kodu göndermez, tekrar gönderme 60 saniye kapalı', (tester) async {
    const kullanici = Kullanici(
      kullaniciId: 1,
      adSoyad: 'Arda Yeşilbaş',
      email: 'arda@ornek.com',
      rol: 'Uye',
      epostaDogrulandi: false,
    );
    await tester.pumpWidget(
      const MaterialApp(home: DogrulamaEkrani(kullanici: kullanici, kodGonderildi: true)),
    );
    // Geri sayım ilk kareden sonra başlar.
    await tester.pump();

    expect(find.textContaining('arda@ornek.com'), findsOneWidget);
    expect(find.text('Kodu tekrar gönder (60 sn)'), findsOneWidget);

    await tester.tap(find.text('Doğrula'));
    await tester.pump();
    expect(find.text('Kod gerekli.'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Kodu tekrar gönder (59 sn)'), findsOneWidget);

    // Ekran kapanınca sayaç durur; testin sonunda bekleyen zamanlayıcı kalmaz.
    await tester.pumpWidget(const SizedBox());
  });
}
