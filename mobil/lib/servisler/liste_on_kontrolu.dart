import 'dart:io';
import 'dart:ui' as ui;

import 'package:diyetbutcem/yardimcilar/arama.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Fotoğraf sunucuya gitmeden önce telefonda yapılan kontrolün sonucu.
enum OnKontrol {
  /// Diyet listesine benzer yazı var: gönderilir.
  liste,

  /// Fotoğraf çok küçük (ör. internetteki bir küçük resim): yazılar okunamayacak kadar küçük.
  cokKucuk,

  /// Fotoğrafta neredeyse hiç yazı yok.
  yaziYok,

  /// Yazı var ama diyet listesine benzemiyor.
  listeyeBenzemiyor,
}

/// Diyet listelerinde sık geçen sözcüklerin sadeleştirilmiş başları ("bardağı" → "barda", "kaşık" → "kasi").
/// Dört harften kısa olanlar sözcüğün tamamıyla karşılaştırılır.
const List<String> _listeSozcukleri = [
  // öğünler
  'kahvalt', 'ogle', 'aksam', 'ogun', 'ara', 'gece', 'sabah', 'ikindi', 'kusluk', 'yatmadan', 'diyet', 'menu',
  // ölçüler
  'barda', 'dilim', 'kasi', 'adet', 'porsiyon', 'kase', 'avuc', 'kibrit', 'gram', 'tabak', 'fincan', 'g', 'gr',
  'ml', 'kcal', 'kalori',
  // besinler
  'yumurta', 'peynir', 'ekme', 'sut', 'yogurt', 'ayran', 'kefir', 'salata', 'meyve', 'sebze', 'tavuk', 'balik',
  'kiyma', 'pilav', 'bulgur', 'makarna', 'corba', 'ceviz', 'badem', 'findik', 'zeytin', 'domates', 'elma', 'muz',
  'portakal', 'mercimek', 'nohut', 'fasulye', 'yulaf', 'bal', 'pekmez', 'et', 'hindi', 'somon', 'lor', 'kasar',
];

/// Telefonda okunan metin bir diyet listesine benziyor mu? En az iki farklı ipucu sözcüğü (öğün, ölçü ya da besin
/// adı) gerekir. Saf işlevdir: testlerde doğrudan denenir.
OnKontrol listeBenzerligi(String metin) {
  final sozcukler = aramaMetni(metin).split(RegExp(r'[^a-z0-9]+')).where((s) => s.isNotEmpty).toList();
  if (sozcukler.length < 4) return OnKontrol.yaziYok;

  final bulunan = <String>{};
  for (final sozcuk in sozcukler) {
    for (final ipucu in _listeSozcukleri) {
      final uyuyor = ipucu.length < 4 ? sozcuk == ipucu : sozcuk.startsWith(ipucu);
      if (uyuyor) bulunan.add(ipucu);
    }
  }
  return bulunan.length >= 2 ? OnKontrol.liste : OnKontrol.listeyeBenzemiyor;
}

/// Uzun kenarı bundan küçük fotoğraflarda yazı okunamaz (telefon kamerası en az 1000 piksel verir; internetteki küçük
/// resimler 200 piksel kadardır).
const int enAzKenar = 600;

/// Fotoğrafın genişliği ve yüksekliği (piksel); okunamazsa null. Fotoğrafın tamamı açılmaz, yalnızca başlığı okunur.
Future<(int, int)?> fotografBoyutu(String dosyaYolu) async {
  try {
    final tampon = await ui.ImmutableBuffer.fromUint8List(await File(dosyaYolu).readAsBytes());
    final tanim = await ui.ImageDescriptor.encoded(tampon);
    final boyut = (tanim.width, tanim.height);
    tanim.dispose();
    tampon.dispose();
    return boyut;
  } catch (_) {
    return null;
  }
}

/// Fotoğraftaki yazıyı telefonda okur (Google ML Kit; internet gerekmez, fotoğraf telefondan çıkmaz) ve listeye
/// benzeyip benzemediğini söyler. Telefonda okunamazsa liste sayılır: bu kontrol göndermeyi hiçbir zaman engellemez.
Future<OnKontrol> fotografiOnKontrolEt(String dosyaYolu) async {
  final boyut = await fotografBoyutu(dosyaYolu);
  if (boyut != null && (boyut.$1 > boyut.$2 ? boyut.$1 : boyut.$2) < enAzKenar) return OnKontrol.cokKucuk;

  final okuyucu = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final sonuc = await okuyucu.processImage(InputImage.fromFilePath(dosyaYolu));
    return listeBenzerligi(sonuc.text);
  } catch (_) {
    return OnKontrol.liste;
  } finally {
    await okuyucu.close();
  }
}
