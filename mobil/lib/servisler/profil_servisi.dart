import 'package:diyetbutcem/modeller/profil.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';

/// Profil: ad soyad, bütçe, dönem, alerjiler ve sevmediği besinler.
class ProfilServisi {
  final ApiIstemci _api = ApiIstemci.ornek;

  Future<Profil> getir() async {
    final veri = await _api.get('/api/profil');
    return Profil.fromJson(veri as Map<String, dynamic>);
  }

  /// [butce] boşsa (null) bütçe silinir. [donem]: "Hafta" ya da "Ay".
  Future<Profil> guncelle({
    required String adSoyad,
    required double? butce,
    required String donem,
  }) async {
    final veri = await _api.put(
      '/api/profil',
      govde: {'adSoyad': adSoyad, 'butce': butce, 'donem': donem},
    );
    return Profil.fromJson(veri as Map<String, dynamic>);
  }

  /// Seçilebilecek 14 alerjen, Türkçe alfabe sırasıyla.
  Future<List<Alerjen>> alerjenSecenekleri() async {
    final veri = await _api.get('/api/alerjenler') as List<dynamic>;
    return [for (final alerjen in veri) Alerjen.fromJson(alerjen as Map<String, dynamic>)];
  }

  /// Alerjen listesini değiştirir. Liste doluysa [acikRiza] true olmalı (KVKK).
  /// Rıza geri alınırsa (false ve boş liste) kayıtlı alerjiler silinir.
  Future<Profil> alerjenleriKaydet(List<int> alerjenIdleri, {required bool acikRiza}) async {
    final veri = await _api.put(
      '/api/profil/alerjenler',
      govde: {'alerjenIdleri': alerjenIdleri, 'acikRiza': acikRiza},
    );
    return Profil.fromJson(veri as Map<String, dynamic>);
  }

  /// Sevmediği besinleri verilen listeyle değiştirir; boş liste hepsini kaldırır.
  /// [kesinIdleri]: bunlardan hiçbir planda yer almayacak olanlar (alerji gibi).
  Future<Profil> sevmedikleriKaydet(List<int> besinIdleri, List<int> kesinIdleri) async {
    final veri = await _api.put(
      '/api/profil/sevmediklerim',
      govde: {'besinIdleri': besinIdleri, 'kesinIdleri': kesinIdleri},
    );
    return Profil.fromJson(veri as Map<String, dynamic>);
  }
}
