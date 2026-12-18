/// Sayı, gram ve tarihleri Türkçe yazımla gösterme.
library;

const List<String> _aylar = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
const List<String> _gunler = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

/// 1.5 → "1,5"; 2.0 → "2"; en fazla iki ondalık.
String sayiYaz(double sayi) {
  final metin = sayi.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  return metin.replaceAll('.', ',');
}

/// 206.3 → "206 g"; 12.5 → "12,5 g". Büyük gramlarda ondalık gösterilmez.
String gramYaz(double gram) => gram >= 100 ? '${gram.round()} g' : '${sayiYaz(gram)} g';

/// "18 Ara"
String kisaTarih(DateTime tarih) => '${tarih.day} ${_aylar[tarih.month - 1]}';

/// "Cum 18 Ara"
String gunluTarih(DateTime tarih) => '${_gunler[tarih.weekday - 1]} ${kisaTarih(tarih)}';

/// "1,5" ya da "1.5" gibi kullanıcı girişini sayıya çevirir; geçersizse null.
double? sayiOku(String metin) => double.tryParse(metin.trim().replaceAll(',', '.'));
