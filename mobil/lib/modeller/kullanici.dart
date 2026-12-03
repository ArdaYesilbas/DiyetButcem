/// API'nin döndürdüğü kullanıcı bilgisi (API'deki KullaniciYaniti).
class Kullanici {
  const Kullanici({
    required this.kullaniciId,
    required this.adSoyad,
    required this.email,
    required this.rol,
    required this.epostaDogrulandi,
  });

  factory Kullanici.fromJson(Map<String, dynamic> json) {
    return Kullanici(
      kullaniciId: json['kullaniciId'] as int,
      adSoyad: json['adSoyad'] as String,
      email: json['email'] as String,
      rol: json['rol'] as String,
      // Alan yoksa sunucu e-posta doğrulamasından önceki sürümdür; o sürümde doğrulama yoktu.
      epostaDogrulandi: json['epostaDogrulandi'] as bool? ?? true,
    );
  }

  final int kullaniciId;
  final String adSoyad;
  final String email;

  /// "Admin" ya da "Uye".
  final String rol;

  /// E-postasına gelen kodu girdi mi? Girmediyse uygulama önce doğrulama ekranını açar.
  final bool epostaDogrulandi;

  bool get adminMi => rol == 'Admin';

  /// Karşılama metinleri için yalnızca ilk ad.
  String get ad => adSoyad.trim().split(' ').first;

  /// Profilde ad soyad değişince ekranların güncel adı göstermesi için.
  Kullanici adSoyadIle(String yeniAdSoyad) => Kullanici(
        kullaniciId: kullaniciId,
        adSoyad: yeniAdSoyad,
        email: email,
        rol: rol,
        epostaDogrulandi: epostaDogrulandi,
      );
}
