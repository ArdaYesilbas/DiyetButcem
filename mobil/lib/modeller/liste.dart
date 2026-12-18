/// Öğünlerin API'deki adları, günün içindeki sırasıyla.
const List<String> ogunler = ['kahvalti', 'ara1', 'ogle', 'ara2', 'aksam', 'gece'];

/// Öğünün ekranda görünen adı.
String ogunAdi(String ogun) => switch (ogun) {
      'kahvalti' => 'Kahvaltı',
      'ara1' => 'Ara öğün (sabah)',
      'ogle' => 'Öğle',
      'ara2' => 'Ara öğün (ikindi)',
      'aksam' => 'Akşam',
      'gece' => 'Gece',
      _ => ogun,
    };

/// Seçenek grubunun ekranda görünen adı: 1 → "A", 2 → "B"... 0 seçenek değildir.
String secenekAdi(int secenekNo) =>
    secenekNo <= 0 ? '' : String.fromCharCode('A'.codeUnitAt(0) + (secenekNo - 1) % 26);

/// Diyet türleri (API'deki DiyetTuru). null: standart.
const List<String> diyetTurleri = ['Ketojenik', 'Vejetaryen', 'Vegan'];

/// Listenin bir kalemi (API'deki ListeKalemiYaniti). Fotoğraftan okunup henüz kaydedilmemiş kalemde
/// [listeKalemiId] null'dır. Aynı öğünde aynı [secenekNo] (0 değilse) "veya"lı seçeneklerdir.
class ListeKalemi {
  const ListeKalemi({
    this.listeKalemiId,
    required this.ogun,
    required this.hamMetin,
    this.besinId,
    this.besinAd,
    this.miktar,
    this.birim,
    this.gram,
    this.secenekNo = 0,
  });

  factory ListeKalemi.fromJson(Map<String, dynamic> json) {
    return ListeKalemi(
      listeKalemiId: json['listeKalemiId'] as int?,
      ogun: json['ogun'] as String,
      hamMetin: json['hamMetin'] as String,
      besinId: json['besinId'] as int?,
      besinAd: json['besinAd'] as String?,
      miktar: (json['miktar'] as num?)?.toDouble(),
      birim: json['birim'] as String?,
      gram: (json['gram'] as num?)?.toDouble(),
      secenekNo: json['secenekNo'] as int? ?? 0,
    );
  }

  final int? listeKalemiId;
  final String ogun;

  /// Listede yazan metin ("1 su bardağı süt"). Elle eklenen kalemde besin adı ve miktardan oluşur.
  final String hamMetin;

  final int? besinId;
  final String? besinAd;
  final double? miktar;

  /// "g", "ml" ya da besinin ev ölçülerinden biri ("su bardağı").
  final String? birim;
  final double? gram;
  final int secenekNo;

  /// Besini ve gramı belli: plana alınabilir.
  bool get tamam => besinId != null && gram != null && gram! > 0;

  Map<String, dynamic> toJson() => {
        'listeKalemiId': listeKalemiId,
        'ogun': ogun,
        'hamMetin': hamMetin,
        'besinId': besinId,
        'miktar': miktar,
        'birim': birim,
        'gram': gram,
        'secenekNo': secenekNo,
      };

  /// Öğünü ya da seçeneği değişmiş kopya.
  ListeKalemi tasi({String? ogun, int? secenekNo}) => ListeKalemi(
        listeKalemiId: listeKalemiId,
        ogun: ogun ?? this.ogun,
        hamMetin: hamMetin,
        besinId: besinId,
        besinAd: besinAd,
        miktar: miktar,
        birim: birim,
        gram: gram,
        secenekNo: secenekNo ?? this.secenekNo,
      );
}

/// Listelerim ekranındaki satır (API'deki ListeOzetYaniti).
class DiyetListesiOzet {
  const DiyetListesiOzet({
    required this.diyetListesiId,
    required this.baslik,
    required this.kaynak,
    required this.diyetTuru,
    required this.olusturmaTarihi,
    required this.kalemSayisi,
    required this.eslesmeyenSayisi,
  });

  factory DiyetListesiOzet.fromJson(Map<String, dynamic> json) {
    return DiyetListesiOzet(
      diyetListesiId: json['diyetListesiId'] as int,
      baslik: json['baslik'] as String,
      kaynak: json['kaynak'] as String,
      diyetTuru: json['diyetTuru'] as String?,
      olusturmaTarihi: DateTime.parse(json['olusturmaTarihi'] as String),
      kalemSayisi: json['kalemSayisi'] as int,
      eslesmeyenSayisi: json['eslesmeyenSayisi'] as int,
    );
  }

  final int diyetListesiId;
  final String baslik;

  /// "Foto" ya da "Elle".
  final String kaynak;
  final String? diyetTuru;
  final DateTime olusturmaTarihi;
  final int kalemSayisi;

  /// Besini ya da gramı belli olmayan, plana alınamayacak kalem sayısı.
  final int eslesmeyenSayisi;
}

/// Diyet listesi (API'deki ListeYaniti). Henüz kaydedilmemişse [diyetListesiId] null'dır.
class DiyetListesi {
  const DiyetListesi({
    this.diyetListesiId,
    required this.baslik,
    required this.kaynak,
    this.diyetTuru,
    required this.kalemler,
  });

  factory DiyetListesi.fromJson(Map<String, dynamic> json) {
    return DiyetListesi(
      diyetListesiId: json['diyetListesiId'] as int?,
      baslik: json['baslik'] as String,
      kaynak: json['kaynak'] as String? ?? 'Elle',
      diyetTuru: json['diyetTuru'] as String?,
      kalemler: [
        for (final kalem in json['kalemler'] as List<dynamic>) ListeKalemi.fromJson(kalem as Map<String, dynamic>),
      ],
    );
  }

  final int? diyetListesiId;
  final String baslik;
  final String kaynak;
  final String? diyetTuru;
  final List<ListeKalemi> kalemler;

  Map<String, dynamic> toJson() => {
        'baslik': baslik,
        'kaynak': kaynak,
        'diyetTuru': diyetTuru,
        'kalemler': [for (final kalem in kalemler) kalem.toJson()],
      };
}

/// Fotoğraftan okunan, henüz kaydedilmemiş liste (API'deki ListeTaslagiYaniti).
class ListeTaslagi {
  const ListeTaslagi({
    required this.liste,
    required this.uyarilar,
    required this.kalanHak,
  });

  factory ListeTaslagi.fromJson(Map<String, dynamic> json) {
    return ListeTaslagi(
      liste: DiyetListesi(
        baslik: json['baslik'] as String,
        kaynak: 'Foto',
        diyetTuru: json['diyetTuru'] as String?,
        kalemler: [
          for (final kalem in json['kalemler'] as List<dynamic>) ListeKalemi.fromJson(kalem as Map<String, dynamic>),
        ],
      ),
      uyarilar: [for (final uyari in json['uyarilar'] as List<dynamic>) uyari as String],
      kalanHak: json['kalanHak'] as int,
    );
  }

  final DiyetListesi liste;
  final List<String> uyarilar;

  /// Bugün kalan fotoğraf okuma hakkı.
  final int kalanHak;
}
