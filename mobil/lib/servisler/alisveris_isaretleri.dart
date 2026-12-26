import 'package:shared_preferences/shared_preferences.dart';

/// Alışveriş listesinde "aldım" diye işaretlenen besinler. Yalnızca telefonda durur, sunucuya gitmez.
abstract class AlisverisIsaretleri {
  Future<Set<int>> oku(String anahtar);

  /// Boş küme kaydı siler.
  Future<void> yaz(String anahtar, Set<int> besinIdleri);
}

/// Telefonun ayar deposunda (SharedPreferences) saklar. Gizli bilgi olmadığı için şifreli depo gerekmez.
class TelefondakiIsaretler implements AlisverisIsaretleri {
  // İlk kullanımda açılır: nesneyi oluşturmak telefonun deposuna dokunmaz.
  SharedPreferencesAsync? _depoOrnegi;

  SharedPreferencesAsync get _depo => _depoOrnegi ??= SharedPreferencesAsync();

  @override
  Future<Set<int>> oku(String anahtar) async {
    final kayit = await _depo.getStringList(anahtar) ?? const <String>[];
    final sonuc = <int>{};
    for (final metin in kayit) {
      final id = int.tryParse(metin);
      if (id != null) sonuc.add(id);
    }
    return sonuc;
  }

  @override
  Future<void> yaz(String anahtar, Set<int> besinIdleri) async {
    if (besinIdleri.isEmpty) {
      await _depo.remove(anahtar);
      return;
    }
    await _depo.setStringList(anahtar, [for (final id in besinIdleri) '$id']);
  }
}

/// Bellekte tutar: testlerde telefonun deposu yerine kullanılır.
class BellektekiIsaretler implements AlisverisIsaretleri {
  final Map<String, Set<int>> kayitlar = {};

  @override
  Future<Set<int>> oku(String anahtar) async => {...?kayitlar[anahtar]};

  @override
  Future<void> yaz(String anahtar, Set<int> besinIdleri) async {
    if (besinIdleri.isEmpty) {
      kayitlar.remove(anahtar);
    } else {
      kayitlar[anahtar] = {...besinIdleri};
    }
  }
}
