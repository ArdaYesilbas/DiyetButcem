import 'package:diyetbutcem/ekranlar/giris_ekrani.dart';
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

    await tester.tap(find.text('Hesabın yok mu? Kayıt ol'));
    await tester.pumpAndSettle();

    expect(find.text('Hesap oluştur'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(4));
  });
}
