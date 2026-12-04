import 'package:diyetbutcem/modeller/besin.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';

/// Besin veritabanı: arama ve listeleme.
class BesinServisi {
  final ApiIstemci _api = ApiIstemci.ornek;

  /// Etkin besinler, Türkçe alfabe sırasıyla. [ara] verilirse adında geçenler döner (harf farkı
  /// gözetilmez, adı sözcükle başlayanlar önce); [grupId] verilirse yalnızca o gruptakiler.
  Future<List<Besin>> listele({String? ara, int? grupId}) async {
    final sorgu = <String, String>{
      if (ara != null && ara.trim().isNotEmpty) 'ara': ara.trim(),
      if (grupId != null) 'grupId': '$grupId',
    };
    final yol = Uri(path: '/api/besinler', queryParameters: sorgu.isEmpty ? null : sorgu).toString();
    final veri = await _api.get(yol) as List<dynamic>;
    return [for (final besin in veri) Besin.fromJson(besin as Map<String, dynamic>)];
  }
}
