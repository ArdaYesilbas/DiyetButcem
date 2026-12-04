/// Türkçe metni harf farkı gözetmeden aramak için yardımcılar. API'deki Arama sınıfıyla aynı kuralları uygular.
library;

const _latin = {
  'ç': 'c', 'Ç': 'c',
  'ğ': 'g', 'Ğ': 'g',
  'ı': 'i', 'I': 'i', 'İ': 'i', 'î': 'i', 'Î': 'i',
  'ö': 'o', 'Ö': 'o',
  'ş': 's', 'Ş': 's',
  'ü': 'u', 'Ü': 'u', 'û': 'u', 'Û': 'u',
  'â': 'a', 'Â': 'a',
};

/// Küçük harfe çevirir, Türkçe harfleri Latin karşılığına indirir ve fazla boşlukları siler:
/// "Çilek", "ÇİLEK" ve "cilek" hepsi "cilek" olur.
///
/// Dart'ın toLowerCase'i "İ"yi "i̇" (noktalı iki karakter) yapar; bu yüzden Türkçe harfler önce elle çevrilir.
String aramaMetni(String metin) {
  final sonuc = StringBuffer();
  var oncekiBosluk = true;
  for (final harf in metin.split('')) {
    final c = _latin[harf] ?? harf.toLowerCase();
    if (c.trim().isEmpty) {
      if (oncekiBosluk) continue;
      sonuc.write(' ');
      oncekiBosluk = true;
    } else {
      sonuc.write(c);
      oncekiBosluk = false;
    }
  }
  return sonuc.toString().trimRight();
}

/// Aranan sözcüğün addaki yeri: 0 ad onunla başlıyor, 1 bir sözcük onunla başlıyor, 2 adın içinde geçiyor,
/// -1 geçmiyor. İkisi de [aramaMetni]'nden geçmiş olmalı. Küçük sayı listede önce gelir.
int aramaSirasi(String sadeAd, String sadeAranan) {
  if (sadeAd.startsWith(sadeAranan)) return 0;
  var yer = sadeAd.indexOf(sadeAranan);
  if (yer < 0) return -1;
  final harfVeyaRakam = RegExp(r'[a-z0-9]');
  while (yer >= 0) {
    if (!harfVeyaRakam.hasMatch(sadeAd[yer - 1])) return 1;
    yer = sadeAd.indexOf(sadeAranan, yer + 1);
  }
  return 2;
}
