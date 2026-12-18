import 'dart:typed_data';

import 'package:diyetbutcem/modeller/liste.dart';
import 'package:diyetbutcem/sabitler.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';

/// Diyet listeleri: listeleme, kaydetme, düzenleme, silme ve fotoğraftan okuma.
class ListeServisi {
  final ApiIstemci _api = ApiIstemci.ornek;

  /// Kullanıcının listeleri, en yenisi önce.
  Future<List<DiyetListesiOzet>> listele() async {
    final veri = await _api.get('/api/listeler') as List<dynamic>;
    return [for (final liste in veri) DiyetListesiOzet.fromJson(liste as Map<String, dynamic>)];
  }

  Future<DiyetListesi> getir(int id) async {
    final veri = await _api.get('/api/listeler/$id');
    return DiyetListesi.fromJson(veri as Map<String, dynamic>);
  }

  /// Yeni listeyse oluşturur, kayıtlıysa ([DiyetListesi.diyetListesiId] doluysa) günceller.
  Future<DiyetListesi> kaydet(DiyetListesi liste) async {
    final id = liste.diyetListesiId;
    final veri = id == null
        ? await _api.post('/api/listeler', govde: liste.toJson())
        : await _api.put('/api/listeler/$id', govde: liste.toJson());
    return DiyetListesi.fromJson(veri as Map<String, dynamic>);
  }

  Future<void> sil(int id) async {
    await _api.delete('/api/listeler/$id');
  }

  /// Fotoğraftaki listeyi okur. Sonuç kaydedilmemiş bir taslaktır; kullanıcı düzeltip [kaydet] ile kaydeder.
  /// [onay]: kullanıcı fotoğrafın Google'ın yapay zekâ hizmetine gönderilmesini onayladı.
  Future<ListeTaslagi> fotograftanOku(Uint8List bayt, {required bool onay}) async {
    final veri = await _api.dosyaGonder(
      '/api/listeler/oku',
      bayt: bayt,
      alanAdi: 'fotograf',
      dosyaAdi: 'liste.jpg',
      alanlar: {'onay': onay ? 'true' : 'false'},
      zamanAsimi: okumaZamanAsimi,
    );
    return ListeTaslagi.fromJson(veri as Map<String, dynamic>);
  }
}
