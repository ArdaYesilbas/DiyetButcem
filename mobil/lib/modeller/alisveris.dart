import 'package:diyetbutcem/yardimcilar/bicim.dart';

/// Alışveriş listesinin bir satırı (API'deki AlisverisKalemiYaniti).
class AlisverisKalemi {
  const AlisverisKalemi({
    required this.besinId,
    required this.besinAd,
    required this.grup,
    required this.planGrami,
    required this.miktar,
    required this.birim,
    required this.tutar,
  });

  factory AlisverisKalemi.fromJson(Map<String, dynamic> json) {
    return AlisverisKalemi(
      besinId: json['besinId'] as int,
      besinAd: json['besinAd'] as String,
      grup: json['grup'] as String,
      planGrami: (json['planGrami'] as num).toDouble(),
      miktar: (json['miktar'] as num).toDouble(),
      birim: json['birim'] as String,
      tutar: (json['tutar'] as num?)?.toDouble(),
    );
  }

  final int besinId;
  final String besinAd;
  final String grup;

  /// Plandaki toplam gram (yenilebilir kısım).
  final double planGrami;

  /// Markette alınacak, yukarı yuvarlanmış miktar: [birim] "adet", "kg", "g" ya da "L".
  final double miktar;
  final String birim;

  /// Alınacak miktarın tahmini fiyatı (TL); fiyatı bilinmiyorsa null.
  final double? tutar;

  /// "12 adet", "1,4 kg", "2,1 L", "450 g".
  String get miktarMetni => '${sayiYaz(miktar)} $birim';
}

/// Planın ya da bir haftasının alışveriş listesi (API'deki AlisverisYaniti).
class AlisverisListesi {
  const AlisverisListesi({
    required this.diyetPlaniId,
    required this.listeBaslik,
    required this.baslangicTarihi,
    required this.gunSayisi,
    required this.ilkGun,
    required this.sonGun,
    required this.toplamTutar,
    required this.fiyatsizVar,
    required this.kalemler,
  });

  factory AlisverisListesi.fromJson(Map<String, dynamic> json) {
    return AlisverisListesi(
      diyetPlaniId: json['diyetPlaniId'] as int,
      listeBaslik: json['listeBaslik'] as String,
      baslangicTarihi: DateTime.parse(json['baslangicTarihi'] as String),
      gunSayisi: json['gunSayisi'] as int,
      ilkGun: json['ilkGun'] as int,
      sonGun: json['sonGun'] as int,
      toplamTutar: (json['toplamTutar'] as num).toDouble(),
      fiyatsizVar: json['fiyatsizVar'] as bool,
      kalemler: [
        for (final kalem in json['kalemler'] as List<dynamic>) AlisverisKalemi.fromJson(kalem as Map<String, dynamic>),
      ],
    );
  }

  final int diyetPlaniId;
  final String listeBaslik;
  final DateTime baslangicTarihi;
  final int gunSayisi;

  /// Listenin kapsadığı günler (1'den başlar); bütün plan için 1 ve [gunSayisi].
  final int ilkGun;
  final int sonGun;

  final double toplamTutar;

  /// Fiyatı bilinmediği için tutara katılmayan besin var mı.
  final bool fiyatsizVar;

  /// Sunucunun sırasıyla: önce manav, sonra kasap ve şarküteri, sonra kuru gıda; grup içinde ada göre.
  final List<AlisverisKalemi> kalemler;

  /// Kalemler gruplarına ayrılmış, sunucunun sırası korunarak.
  List<MapEntry<String, List<AlisverisKalemi>>> get gruplar {
    final sonuc = <MapEntry<String, List<AlisverisKalemi>>>[];
    for (final kalem in kalemler) {
      if (sonuc.isEmpty || sonuc.last.key != kalem.grup) {
        sonuc.add(MapEntry(kalem.grup, <AlisverisKalemi>[]));
      }
      sonuc.last.value.add(kalem);
    }
    return sonuc;
  }

  /// Listenin ilk ve son gününün tarihi.
  DateTime get ilkTarih => DateTime(baslangicTarihi.year, baslangicTarihi.month, baslangicTarihi.day + ilkGun - 1);

  DateTime get sonTarih => DateTime(baslangicTarihi.year, baslangicTarihi.month, baslangicTarihi.day + sonGun - 1);
}

/// Planın kaç haftası olduğu; alışveriş listesi hafta hafta da alınabilir: 7 gün → 1, 30 gün → 5.
int haftaSayisi(int gunSayisi) => (gunSayisi + 6) ~/ 7;

/// Telefonda "aldım" işaretlerinin saklandığı anahtar: her plan ve hafta için ayrı.
String isaretAnahtari(int planId, int? hafta) => 'alisveris_${planId}_${hafta ?? 'tum'}';
