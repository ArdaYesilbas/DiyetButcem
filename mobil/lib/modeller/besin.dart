import 'package:diyetbutcem/modeller/profil.dart';

/// Profildeki sevmediği besin: adı, grubu ve kesin kaçınılıp kaçınılmadığı (API'deki SevmedikYaniti).
class BesinOzet {
  const BesinOzet({required this.besinId, required this.ad, required this.grup, this.kesin = false});

  factory BesinOzet.fromJson(Map<String, dynamic> json) {
    return BesinOzet(
      besinId: json['besinId'] as int,
      ad: json['ad'] as String,
      grup: json['grup'] as String,
      // Eski sürüm API bu alanı göndermez.
      kesin: json['kesin'] as bool? ?? false,
    );
  }

  final int besinId;
  final String ad;
  final String grup;

  /// Kesin kaçınılır: alerji gibi hiçbir planda yer almaz. false ise mümkünse yerine başka besin gelir.
  final bool kesin;

  BesinOzet kesinIle(bool yeni) => BesinOzet(besinId: besinId, ad: ad, grup: grup, kesin: yeni);
}

/// Ev ölçüsü: "1 su bardağı" = 206,3 g gibi. Gram, besinin yenilebilir kısmıdır.
class BesinOlcu {
  const BesinOlcu({required this.birim, required this.gram});

  factory BesinOlcu.fromJson(Map<String, dynamic> json) {
    return BesinOlcu(birim: json['birim'] as String, gram: (json['gram'] as num).toDouble());
  }

  final String birim;
  final double gram;
}

/// Paket fiyatı. [paketGram] paketteki yenilebilir gramdır (1 kg muz için 640 g).
class BesinFiyat {
  const BesinFiyat({
    required this.paketFiyat,
    required this.paketGram,
    required this.fiyat100Gram,
    required this.tarih,
  });

  factory BesinFiyat.fromJson(Map<String, dynamic> json) {
    final tarih = json['tarih'] as String?;
    return BesinFiyat(
      paketFiyat: (json['paketFiyat'] as num).toDouble(),
      paketGram: (json['paketGram'] as num).toDouble(),
      fiyat100Gram: (json['fiyat100Gram'] as num).toDouble(),
      tarih: tarih == null ? null : DateTime.parse(tarih),
    );
  }

  final double paketFiyat;
  final double paketGram;
  final double fiyat100Gram;
  final DateTime? tarih;

  /// [gram] gram besinin fiyatı (TL).
  double gramFiyati(double gram) => paketFiyat / paketGram * gram;
}

/// Besin (API'deki BesinYaniti). Değerler 100 g içindir; karbonhidrat lif hariçtir.
class Besin {
  const Besin({
    required this.besinId,
    required this.ad,
    required this.besinGrubuId,
    required this.grup,
    required this.kcal100,
    required this.protein100,
    required this.yag100,
    required this.karb100,
    required this.ketoUygun,
    required this.vejetaryen,
    required this.vegan,
    required this.alerjenler,
    required this.olculer,
    required this.fiyat,
    required this.kaynak,
  });

  factory Besin.fromJson(Map<String, dynamic> json) {
    final fiyat = json['fiyat'] as Map<String, dynamic>?;
    return Besin(
      besinId: json['besinId'] as int,
      ad: json['ad'] as String,
      besinGrubuId: json['besinGrubuId'] as int,
      grup: json['grup'] as String,
      kcal100: (json['kcal100'] as num).toDouble(),
      protein100: (json['protein100'] as num).toDouble(),
      yag100: (json['yag100'] as num).toDouble(),
      karb100: (json['karb100'] as num).toDouble(),
      ketoUygun: json['ketoUygun'] as bool,
      vejetaryen: json['vejetaryen'] as bool,
      vegan: json['vegan'] as bool,
      alerjenler: [
        for (final alerjen in json['alerjenler'] as List<dynamic>)
          Alerjen.fromJson(alerjen as Map<String, dynamic>),
      ],
      olculer: [
        for (final olcu in json['olculer'] as List<dynamic>)
          BesinOlcu.fromJson(olcu as Map<String, dynamic>),
      ],
      fiyat: fiyat == null ? null : BesinFiyat.fromJson(fiyat),
      kaynak: json['kaynak'] as String?,
    );
  }

  final int besinId;
  final String ad;
  final int besinGrubuId;
  final String grup;
  final double kcal100;
  final double protein100;
  final double yag100;
  final double karb100;
  final bool ketoUygun;
  final bool vejetaryen;
  final bool vegan;
  final List<Alerjen> alerjenler;
  final List<BesinOlcu> olculer;

  /// Fiyatı kaynakta bulunamayan besinde null.
  final BesinFiyat? fiyat;

  /// [miktar] tane [birim]in gramı. Birim "g" ya da "ml" ise miktarın kendisi; besinin ev ölçülerinden biriyse
  /// ("su bardağı" ya da "1 su bardağı") miktar çarpı ölçünün gramı. Hesaplanamazsa null.
  double? gramHesapla(double miktar, String birim) {
    if (miktar <= 0) return null;
    final sade = olcuAdi(birim).toLowerCase();
    if (sade == 'g' || sade == 'ml') return miktar;
    for (final olcu in olculer) {
      if (olcuAdi(olcu.birim).toLowerCase() == sade) return miktar * olcu.gram;
    }
    // "adet" → "adet (orta)" gibi.
    for (final olcu in olculer) {
      if (olcuAdi(olcu.birim).toLowerCase().startsWith('$sade ')) return miktar * olcu.gram;
    }
    return null;
  }

  /// Değerlerin kaynağı: "TürKomp #128" ya da "USDA SR28 #11529".
  final String? kaynak;

  BesinOzet get ozet => BesinOzet(besinId: besinId, ad: ad, grup: grup);
}

/// Ev ölçüsünün ekrandaki adı: "1 su bardağı" → "su bardağı".
String olcuAdi(String birim) => birim.startsWith('1 ') ? birim.substring(2) : birim;
