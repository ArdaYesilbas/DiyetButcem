/// Tutarı Türkçe yazımla gösterir: 1500 → "1.500 ₺", 1500.5 → "1.500,50 ₺".
String paraYaz(double tutar) {
  final kurus = (tutar * 100).round();
  final lira = kurus ~/ 100;
  final kalanKurus = kurus % 100;

  // Binlik ayırıcı nokta.
  final rakamlar = lira.toString();
  final parcalar = <String>[];
  for (var son = rakamlar.length; son > 0; son -= 3) {
    final bas = son - 3 < 0 ? 0 : son - 3;
    parcalar.insert(0, rakamlar.substring(bas, son));
  }
  final liraMetni = parcalar.join('.');

  if (kalanKurus == 0) return '$liraMetni ₺';
  return '$liraMetni,${kalanKurus.toString().padLeft(2, '0')} ₺';
}
