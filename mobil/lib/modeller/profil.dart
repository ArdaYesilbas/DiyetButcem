import 'package:diyetbutcem/modeller/besin.dart';

/// Alerjen (API'deki AlerjenYaniti). Gıda etiketlerinde belirtilmesi zorunlu 14 alerjenden biri.
class Alerjen {
  const Alerjen({required this.alerjenId, required this.ad});

  factory Alerjen.fromJson(Map<String, dynamic> json) {
    return Alerjen(alerjenId: json['alerjenId'] as int, ad: json['ad'] as String);
  }

  final int alerjenId;
  final String ad;
}

/// Profil ekranının bilgileri (API'deki ProfilYaniti).
class Profil {
  const Profil({
    required this.adSoyad,
    required this.email,
    required this.butce,
    required this.donem,
    required this.alerjiOnayi,
    required this.alerjenler,
    required this.sevmedikler,
  });

  factory Profil.fromJson(Map<String, dynamic> json) {
    return Profil(
      adSoyad: json['adSoyad'] as String,
      email: json['email'] as String,
      // API ondalıklı sayıyı 1500 ya da 1500.50 olarak gönderebilir; ikisi de double'a çevrilir.
      butce: (json['butce'] as num?)?.toDouble(),
      donem: json['donem'] as String,
      alerjiOnayi: json['alerjiOnayi'] as bool,
      alerjenler: [
        for (final alerjen in json['alerjenler'] as List<dynamic>)
          Alerjen.fromJson(alerjen as Map<String, dynamic>),
      ],
      sevmedikler: [
        // Eski sürüm API bu alanı göndermez: boş liste sayılır.
        for (final besin in json['sevmedikler'] as List<dynamic>? ?? const [])
          BesinOzet.fromJson(besin as Map<String, dynamic>),
      ],
    );
  }

  final String adSoyad;
  final String email;

  /// Dönem başına bütçe (TL). Henüz girilmediyse null.
  final double? butce;

  /// "Hafta" ya da "Ay".
  final String donem;

  /// Alerji bilgisinin saklanmasına açık rıza verildi mi (KVKK)?
  final bool alerjiOnayi;

  final List<Alerjen> alerjenler;

  /// Planlarda önerilmeyecek besinler, Türkçe alfabe sırasıyla.
  final List<BesinOzet> sevmedikler;

  bool get aylik => donem == 'Ay';
}
