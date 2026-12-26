import 'package:diyetbutcem/ekranlar/liste_duzenle_ekrani.dart';
import 'package:diyetbutcem/modeller/besin.dart';
import 'package:diyetbutcem/modeller/liste.dart';
import 'package:diyetbutcem/modeller/profil.dart';
import 'package:diyetbutcem/servisler/liste_on_kontrolu.dart';
import 'package:diyetbutcem/yardimcilar/bicim.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Besin _besin(int id, String ad, List<BesinOlcu> olculer) => Besin(
      besinId: id,
      ad: ad,
      besinGrubuId: 1,
      grup: 'Süt ve yoğurt',
      kcal100: 47,
      protein100: 2.9,
      yag100: 1.5,
      karb100: 5.4,
      ketoUygun: false,
      vejetaryen: true,
      vegan: false,
      alerjenler: const [],
      olculer: olculer,
      fiyat: null,
      kaynak: null,
    );

void main() {
  test('Fotoğraftan okunan taslak API yanıtından okunur', () {
    final taslak = ListeTaslagi.fromJson({
      'baslik': '1. hafta',
      'diyetTuru': null,
      'kalemler': [
        {
          'listeKalemiId': null,
          'ogun': 'kahvalti',
          'hamMetin': '1 su bardağı süt',
          'besinId': 6,
          'besinAd': 'Süt (yarım yağlı)',
          'miktar': 1,
          'birim': 'su bardağı',
          'gram': 206.3,
          'secenekNo': 0,
          'sira': 0,
        },
        {
          'listeKalemiId': null,
          'ogun': 'ogle',
          'hamMetin': '1 kase mercimek çorbası',
          'besinId': null,
          'besinAd': null,
          'miktar': 1,
          'birim': 'kase',
          'gram': null,
          'secenekNo': 0,
          'sira': 1,
        },
      ],
      'uyarilar': ['1 kalem besin listesinde bulunamadı.'],
      'kalanHak': 9,
    });

    expect(taslak.liste.kaynak, 'Foto');
    expect(taslak.liste.diyetListesiId, isNull);
    expect(taslak.liste.kalemler.first.tamam, isTrue);
    expect(taslak.liste.kalemler.last.tamam, isFalse);
    expect(taslak.kalanHak, 9);

    // Kaydederken gönderilen JSON
    final json = taslak.liste.toJson();
    expect(json['kaynak'], 'Foto');
    final kalem = (json['kalemler'] as List).first as Map<String, dynamic>;
    expect(kalem['besinId'], 6);
    expect(kalem['gram'], 206.3);
    expect(kalem.containsKey('sira'), isFalse);
  });

  test('Ev ölçüsünden gram: tam ad, baştaki "1" ve "adet (orta)" gibi ekler', () {
    final sut = _besin(6, 'Süt', const [
      BesinOlcu(birim: '1 su bardağı', gram: 206.3),
      BesinOlcu(birim: '1 adet (orta)', gram: 50),
    ]);
    expect(sut.gramHesapla(1.5, 'su bardağı'), closeTo(309.45, 0.001));
    expect(sut.gramHesapla(2, '1 su bardağı'), closeTo(412.6, 0.001));
    expect(sut.gramHesapla(2, 'adet'), 100);
    expect(sut.gramHesapla(120, 'g'), 120);
    expect(sut.gramHesapla(1, 'kase'), isNull);
    expect(sut.gramHesapla(0, 'g'), isNull);
  });

  test('Telefondaki ön kontrol: liste, yazısız fotoğraf ve başka bir yazı', () {
    expect(
      listeBenzerligi('KAHVALTI\n1 su bardağı yarım yağlı süt\n2 dilim tam buğday ekmeği\nÖĞLE: 150 g ızgara tavuk'),
      OnKontrol.liste,
    );
    expect(listeBenzerligi('Ara öğün: 1 orta boy elma ya da 10 adet badem'), OnKontrol.liste);
    expect(listeBenzerligi(''), OnKontrol.yaziYok);
    expect(listeBenzerligi('EXIT 12'), OnKontrol.yaziYok);
    expect(
      listeBenzerligi('Fatura no 2026/118 toplam tutar KDV dahil 1.250 TL son ödeme tarihi 25 Aralık'),
      OnKontrol.listeyeBenzemiyor,
    );
  });

  test('Biçimler Türkçe', () {
    expect(sayiYaz(1.5), '1,5');
    expect(sayiYaz(2), '2');
    expect(sayiYaz(100), '100');
    expect(gramYaz(206.3), '206 g');
    expect(gramYaz(12.5), '12,5 g');
    expect(kisaTarih(DateTime(2026, 12, 18)), '18 Ara');
    expect(gunluTarih(DateTime(2026, 12, 18)), 'Cum 18 Ara');
    expect(sayiOku(' 1,5 '), 1.5);
    expect(sayiOku('abc'), isNull);
    expect(secenekAdi(1), 'A');
    expect(secenekAdi(2), 'B');
    expect(ogunAdi('ara2'), 'Ara öğün (ikindi)');
  });

  testWidgets('Liste düzenleme: eksik kalem uyarısı, kaydederken öğün sırası', (tester) async {
    DiyetListesi? kaydedilen;
    const liste = DiyetListesi(
      baslik: 'Deneme listesi',
      kaynak: 'Foto',
      kalemler: [
        ListeKalemi(ogun: 'aksam', hamMetin: '1 kase yoğurt', besinId: 7, besinAd: 'Yoğurt', gram: 200),
        ListeKalemi(ogun: 'kahvalti', hamMetin: '1 kase mercimek çorbası'),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<bool>(
                  builder: (_) => ListeDuzenleEkrani(
                    liste: liste,
                    uyarilar: const ['1 kalem besin listesinde bulunamadı.'],
                    besinleriGetir: () async => [_besin(7, 'Yoğurt', const [])],
                    profilGetir: () async => const Profil(
                      adSoyad: 'Deneme',
                      email: 'deneme@ornek.com',
                      butce: null,
                      donem: 'Hafta',
                      alerjiOnayi: false,
                      alerjenler: [],
                      sevmedikler: [BesinOzet(besinId: 7, ad: 'Yoğurt', grup: 'Süt ve yoğurt')],
                    ),
                    kaydet: (yeni) async {
                      kaydedilen = yeni;
                      return yeni;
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

    // Ekranda birden çok kaydırılabilir alan var (metin kutuları da öyle): listenin kendisi kaydırılır.
    final kaydirma = find.byType(Scrollable).first;
    expect(find.text('Yeni liste'), findsOneWidget);
    expect(find.text('1 kalem besin listesinde bulunamadı.'), findsOneWidget);
    expect(find.textContaining('1 satırın besini ya da miktarı eksik'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('Besin seçilmedi'), 200, scrollable: kaydirma);
    expect(find.textContaining('Besin seçilmedi'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Yoğurt'), 200, scrollable: kaydirma);
    expect(find.text('Yoğurt'), findsOneWidget);
    // Sevilmeyen besin listede işaretlenir.
    expect(find.textContaining('Sevmediğin besin: planda yerine başka besin gelir'), findsOneWidget);

    // Üstteki ✓ düğmesi de kaydeder; burada alttaki düğme denenir.
    expect(find.byTooltip('Listeyi kaydet'), findsOneWidget);
    final kaydetDugmesi = find.text('Listeyi kaydet');
    await tester.scrollUntilVisible(kaydetDugmesi, 200, scrollable: kaydirma);
    // Düğme zaten çizilmişse kaydırma tek adımda yapılır; yeni yeri bir kare sonra bilinir, o yüzden önce kare çizilir.
    await tester.pumpAndSettle();
    await tester.tap(kaydetDugmesi);
    await tester.pumpAndSettle();

    expect(kaydedilen, isNotNull);
    expect(kaydedilen!.kalemler.map((k) => k.ogun), ['kahvalti', 'aksam']);
    expect(find.text('Aç'), findsOneWidget);
  });
}
