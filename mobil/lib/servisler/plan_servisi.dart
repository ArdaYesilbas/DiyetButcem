import 'dart:math';

import 'package:diyetbutcem/modeller/alisveris.dart';
import 'package:diyetbutcem/modeller/plan.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';

/// Planlar: oluşturma, listeleme, görüntüleme, silme, bir besini elle değiştirme ve alışveriş listesi.
class PlanServisi {
  final ApiIstemci _api = ApiIstemci.ornek;

  /// Kullanıcının planları, en yenisi önce.
  Future<List<PlanOzet>> listele() async {
    final veri = await _api.get('/api/planlar') as List<dynamic>;
    return [for (final plan in veri) PlanOzet.fromJson(plan as Map<String, dynamic>)];
  }

  Future<Plan> getir(int id) async {
    final veri = await _api.get('/api/planlar/$id');
    return Plan.fromJson(veri as Map<String, dynamic>);
  }

  /// Listeden plan oluşturur. [istekAnahtari] aynı kalırsa (bağlantı koptuğunda tekrar denerken) sunucu ikinci
  /// bir plan açmaz, ilkini döner; her yeni plan için [yeniIstekAnahtari] ile bir kez üretilir.
  Future<Plan> olustur({
    required int diyetListesiId,
    required int gunSayisi,
    required DateTime baslangic,
    required String istekAnahtari,
  }) async {
    final tarih = '${baslangic.year.toString().padLeft(4, '0')}-'
        '${baslangic.month.toString().padLeft(2, '0')}-${baslangic.day.toString().padLeft(2, '0')}';
    final veri = await _api.post(
      '/api/planlar',
      govde: {'diyetListesiId': diyetListesiId, 'gunSayisi': gunSayisi, 'baslangicTarihi': tarih},
      ekBasliklar: {'Idempotency-Key': istekAnahtari},
    );
    return Plan.fromJson(veri as Map<String, dynamic>);
  }

  Future<void> sil(int id) async {
    await _api.delete('/api/planlar/$id');
  }

  /// Planın alışveriş listesi. [hafta] boşsa bütün plan; 1. hafta 1-7. günler, 2. hafta 8-14. günler...
  Future<AlisverisListesi> alisveris(int planId, {int? hafta}) async {
    final sorgu = hafta == null ? '' : '?hafta=$hafta';
    final veri = await _api.get('/api/planlar/$planId/alisveris$sorgu');
    return AlisverisListesi.fromJson(veri as Map<String, dynamic>);
  }

  /// Plandaki bir besinin yerine konabilecek besinler.
  Future<KalemSecenekleri> secenekler(int planId, int kalemId) async {
    final veri = await _api.get('/api/planlar/$planId/kalemler/$kalemId/secenekler');
    return KalemSecenekleri.fromJson(veri as Map<String, dynamic>);
  }

  /// Plandaki besini seçilen besinle değiştirir ve planın yeni hâlini döner.
  /// [tumGunler]: aynı kalem planın bütün günlerinde değişir. [sevmediklereEkle]: eski besin sevmediklerine eklenir.
  Future<Plan> kalemiDegistir(
    int planId,
    int kalemId, {
    required int besinId,
    required bool tumGunler,
    required bool sevmediklereEkle,
  }) async {
    final veri = await _api.put(
      '/api/planlar/$planId/kalemler/$kalemId',
      govde: {'besinId': besinId, 'tumGunler': tumGunler, 'sevmediklereEkle': sevmediklereEkle},
    );
    return Plan.fromJson(veri as Map<String, dynamic>);
  }

  /// Rastgele bir GUID (sürüm 4): "Idempotency-Key" başlığı için.
  static String yeniIstekAnahtari() {
    final rastgele = Random.secure();
    final b = List<int>.generate(16, (_) => rastgele.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final hex = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
