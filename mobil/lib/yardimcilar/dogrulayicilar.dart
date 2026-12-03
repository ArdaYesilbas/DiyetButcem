// Form alanlarının kontrolleri. Mesajlar API'deki kurallarla (DataAnnotations) aynı;
// böylece hatalı bilgi sunucuya gitmeden telefonda yakalanır.

final RegExp _epostaDeseni = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? adSoyadDogrula(String? deger) {
  final metin = deger?.trim() ?? '';
  if (metin.isEmpty) return 'Ad soyad gerekli.';
  if (metin.length < 2 || metin.length > 100) {
    return 'Ad soyad 2 ile 100 karakter arasında olmalı.';
  }
  return null;
}

String? epostaDogrula(String? deger) {
  final metin = deger?.trim() ?? '';
  if (metin.isEmpty) return 'E-posta gerekli.';
  if (metin.length > 150 || !_epostaDeseni.hasMatch(metin)) {
    return 'Geçerli bir e-posta yaz.';
  }
  return null;
}

String? sifreDogrula(String? deger) {
  final metin = deger ?? '';
  if (metin.isEmpty) return 'Şifre gerekli.';
  if (metin.length < 8) return 'Şifre en az 8 karakter olmalı.';
  if (metin.length > 100) return 'Şifre en fazla 100 karakter olabilir.';
  return null;
}

final RegExp _kodDeseni = RegExp(r'^[0-9]{6}$');

/// E-postaya gelen 6 haneli kod.
String? kodDogrula(String? deger) {
  final metin = deger?.trim() ?? '';
  if (metin.isEmpty) return 'Kod gerekli.';
  if (!_kodDeseni.hasMatch(metin)) return 'Kod 6 haneli bir sayı olmalı.';
  return null;
}

/// Bütçe metnini sayıya çevirir: "1500", "1.500", "1500,50" ve "1500.50" kabul edilir.
/// Boşsa ya da sayı değilse null.
double? butceCoz(String? deger) {
  var metin = (deger ?? '')
      .replaceAll(RegExp(r'\s|₺|tl', caseSensitive: false), '');
  if (metin.isEmpty) return null;

  final virgul = metin.contains(',');
  if (virgul) {
    // Türkçe yazım: nokta binlik ayırıcı, virgül ondalık.
    metin = metin.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(metin)) {
    // "1.500" ya da "12.000": nokta binlik ayırıcıdır.
    metin = metin.replaceAll('.', '');
  }
  final tutar = double.tryParse(metin);
  // "NaN" ya da "Infinity" gibi yazımlar sayı sayılmaz.
  return (tutar == null || !tutar.isFinite) ? null : tutar;
}

/// Bütçe isteğe bağlı; yazıldıysa 1 ile 1.000.000 TL arasında olmalı (API'deki kuralla aynı).
String? butceDogrula(String? deger) {
  if ((deger ?? '').trim().isEmpty) return null;
  final tutar = butceCoz(deger);
  if (tutar == null) return 'Bütçeyi sayı olarak yaz, ör. 1500.';
  if (tutar < 1 || tutar > 1000000) return 'Bütçe 1 ile 1.000.000 TL arasında olmalı.';
  return null;
}
