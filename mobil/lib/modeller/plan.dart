import 'package:diyetbutcem/modeller/liste.dart';

/// Planın bir kalemi (API'deki PlanKalemiYaniti).
class PlanKalemi {
  const PlanKalemi({
    required this.planKalemiId,
    required this.gunNo,
    required this.ogun,
    required this.besinId,
    required this.besinAd,
    required this.gram,
    required this.maliyet,
    required this.fiyatVar,
    required this.degisimNedeni,
    required this.asilBesinAd,
    required this.hamMetin,
    required this.sira,
  });

  factory PlanKalemi.fromJson(Map<String, dynamic> json) {
    return PlanKalemi(
      planKalemiId: json['planKalemiId'] as int,
      gunNo: json['gunNo'] as int,
      ogun: json['ogun'] as String,
      besinId: json['besinId'] as int,
      besinAd: json['besinAd'] as String,
      gram: (json['gram'] as num).toDouble(),
      maliyet: (json['maliyet'] as num).toDouble(),
      fiyatVar: json['fiyatVar'] as bool,
      degisimNedeni: json['degisimNedeni'] as String?,
      asilBesinAd: json['asilBesinAd'] as String?,
      hamMetin: json['hamMetin'] as String?,
      sira: json['sira'] as int,
    );
  }

  final int planKalemiId;
  final int gunNo;
  final String ogun;
  final int besinId;
  final String besinAd;
  final double gram;

  /// TL. Fiyatı bilinmeyen besinde 0 ([fiyatVar] false).
  final double maliyet;
  final bool fiyatVar;

  /// Boşsa besin listedekinin aynısıdır. "Butce", "Alerji", "Sevmiyor", "Cesitlilik" ya da "Kullanici".
  final String? degisimNedeni;

  /// Değiştiyse listedeki besin.
  final String? asilBesinAd;

  /// Listede yazan metin.
  final String? hamMetin;
  final int sira;

  bool get degisti => degisimNedeni != null;
}

/// Planım'da bir kalemin yerine konabilecek besin (API'deki KalemSecenegiYaniti).
class KalemSecenegi {
  const KalemSecenegi({
    required this.besinId,
    required this.besinAd,
    required this.gram,
    required this.maliyet,
    required this.listedekiBesin,
    required this.ayniTur,
  });

  factory KalemSecenegi.fromJson(Map<String, dynamic> json) {
    return KalemSecenegi(
      besinId: json['besinId'] as int,
      besinAd: json['besinAd'] as String,
      gram: (json['gram'] as num).toDouble(),
      maliyet: (json['maliyet'] as num?)?.toDouble(),
      listedekiBesin: json['listedekiBesin'] as bool,
      ayniTur: json['ayniTur'] as bool,
    );
  }

  final int besinId;
  final String besinAd;

  /// Listedeki besinle aynı kaloriyi veren miktar.
  final double gram;

  /// Bir öğünlük tahmini fiyat (TL); fiyatı bilinmiyorsa null.
  final double? maliyet;

  /// Diyetisyenin listesindeki besin (plan onu değiştirmişti).
  final bool listedekiBesin;

  /// Listedeki besinle aynı türden (mercimek yerine nohut, somon yerine hamsi).
  final bool ayniTur;
}

/// Bir plan kaleminin değiştirme seçenekleri, en uygunu önce (API'deki KalemSecenekleriYaniti).
class KalemSecenekleri {
  const KalemSecenekleri({
    required this.planKalemiId,
    required this.besinAd,
    required this.gram,
    required this.maliyet,
    required this.fiyatVar,
    required this.asilBesinAd,
    required this.ayniKalemSayisi,
    required this.secenekler,
  });

  factory KalemSecenekleri.fromJson(Map<String, dynamic> json) {
    return KalemSecenekleri(
      planKalemiId: json['planKalemiId'] as int,
      besinAd: json['besinAd'] as String,
      gram: (json['gram'] as num).toDouble(),
      maliyet: (json['maliyet'] as num).toDouble(),
      fiyatVar: json['fiyatVar'] as bool,
      asilBesinAd: json['asilBesinAd'] as String?,
      ayniKalemSayisi: json['ayniKalemSayisi'] as int,
      secenekler: [
        for (final secenek in json['secenekler'] as List<dynamic>) KalemSecenegi.fromJson(secenek as Map<String, dynamic>),
      ],
    );
  }

  final int planKalemiId;
  final String besinAd;
  final double gram;
  final double maliyet;
  final bool fiyatVar;

  /// Plan listedeki besini değiştirmişse listedeki besin.
  final String? asilBesinAd;

  /// "Bütün günlerde" seçilirse değişecek gün sayısı (bu gün dahil).
  final int ayniKalemSayisi;
  final List<KalemSecenegi> secenekler;
}

/// Değişim nedeninin ekranda görünen hâli.
String degisimMetni(String neden) => switch (neden) {
      'Butce' => 'Bütçe için değişti',
      'Alerji' => 'Alerjin nedeniyle değişti',
      'Sevmiyor' => 'Sevmediğin için değişti',
      'Cesitlilik' => 'Çeşitlilik için değişti',
      'Kullanici' => 'Senin seçimin',
      _ => 'Değişti',
    };

/// Planlarım listesindeki satır (API'deki PlanOzetYaniti).
class PlanOzet {
  const PlanOzet({
    required this.diyetPlaniId,
    required this.diyetListesiId,
    required this.listeBaslik,
    required this.baslangicTarihi,
    required this.gunSayisi,
    required this.butce,
    required this.tahminiMaliyet,
  });

  factory PlanOzet.fromJson(Map<String, dynamic> json) {
    return PlanOzet(
      diyetPlaniId: json['diyetPlaniId'] as int,
      diyetListesiId: json['diyetListesiId'] as int,
      listeBaslik: json['listeBaslik'] as String,
      baslangicTarihi: DateTime.parse(json['baslangicTarihi'] as String),
      gunSayisi: json['gunSayisi'] as int,
      butce: (json['butce'] as num).toDouble(),
      tahminiMaliyet: (json['tahminiMaliyet'] as num).toDouble(),
    );
  }

  final int diyetPlaniId;
  final int diyetListesiId;
  final String listeBaslik;
  final DateTime baslangicTarihi;
  final int gunSayisi;
  final double butce;
  final double tahminiMaliyet;
}

/// Plan (API'deki PlanYaniti). [uyarilar] yalnızca plan oluşturulurken dolu gelir.
class Plan {
  const Plan({
    required this.ozet,
    required this.kalemler,
    required this.uyarilar,
  });

  factory Plan.fromJson(Map<String, dynamic> json) {
    return Plan(
      ozet: PlanOzet.fromJson(json),
      kalemler: [
        for (final kalem in json['kalemler'] as List<dynamic>) PlanKalemi.fromJson(kalem as Map<String, dynamic>),
      ],
      uyarilar: [for (final uyari in json['uyarilar'] as List<dynamic>? ?? const []) uyari as String],
    );
  }

  final PlanOzet ozet;
  final List<PlanKalemi> kalemler;
  final List<String> uyarilar;

  int get id => ozet.diyetPlaniId;

  /// [gunNo]. günün kalemleri, öğünlere ayrılmış (öğün sırasıyla; boş öğün yok).
  List<MapEntry<String, List<PlanKalemi>>> gununOgunleri(int gunNo) {
    final gunun = kalemler.where((k) => k.gunNo == gunNo).toList()..sort((a, b) => a.sira.compareTo(b.sira));
    return [
      for (final ogun in ogunler)
        if (gunun.any((k) => k.ogun == ogun)) MapEntry(ogun, [for (final k in gunun) if (k.ogun == ogun) k]),
    ];
  }

  /// [gunNo]. günün tahmini maliyeti (TL).
  double gunMaliyeti(int gunNo) =>
      kalemler.where((k) => k.gunNo == gunNo).fold(0.0, (toplam, k) => toplam + k.maliyet);

  /// Fiyatı bilinmeyen besinlerin adları (maliyete katılmadılar).
  List<String> get fiyatsizBesinler {
    final adlar = <String>{for (final k in kalemler) if (!k.fiyatVar) k.besinAd};
    return adlar.toList();
  }
}
