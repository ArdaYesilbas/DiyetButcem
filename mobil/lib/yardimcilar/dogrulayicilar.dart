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
