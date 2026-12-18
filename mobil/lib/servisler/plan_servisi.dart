import 'dart:math';

import 'package:diyetbutcem/modeller/plan.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';

/// Planlar: oluşturma, listeleme, görüntüleme ve silme.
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
