/// API'nin döndürdüğü kullanıcı bilgisi (API'deki KullaniciYaniti).
class Kullanici {
  const Kullanici({
    required this.kullaniciId,
    required this.adSoyad,
    required this.email,
    required this.rol,
  });

  factory Kullanici.fromJson(Map<String, dynamic> json) {
    return Kullanici(
      kullaniciId: json['kullaniciId'] as int,
      adSoyad: json['adSoyad'] as String,
      email: json['email'] as String,
      rol: json['rol'] as String,
    );
  }

  final int kullaniciId;
  final String adSoyad;
  final String email;

  /// "Admin" ya da "Uye".
  final String rol;

  bool get adminMi => rol == 'Admin';

  /// Karşılama metinleri için yalnızca ilk ad.
  String get ad => adSoyad.split(' ').first;
}
