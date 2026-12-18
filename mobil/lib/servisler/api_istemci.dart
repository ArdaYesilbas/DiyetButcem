import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:diyetbutcem/sabitler.dart';
import 'package:diyetbutcem/servisler/token_deposu.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// API isteği başarısız olunca fırlatılır. [mesaj] kullanıcıya gösterilebilecek Türkçe metindir.
class ApiHatasi implements Exception {
  const ApiHatasi(this.mesaj, {this.durumKodu, this.bekleSaniye});

  final String mesaj;

  /// HTTP durum kodu. Sunucuya hiç ulaşılamadıysa null.
  final int? durumKodu;

  /// Tekrar denemeden önce beklenecek süre (saniye): çok fazla deneme (429) ya da sunucunun
  /// e-posta sınırı dolduğunda (503) gelir. Ekranlar bununla geri sayım gösterir.
  final int? bekleSaniye;

  /// Oturum yok ya da süresi dolmuş (401).
  bool get oturumYok => durumKodu == 401;

  @override
  String toString() => mesaj;
}

/// API'ye giden bütün istekler buradan geçer.
///
/// - Kayıtlı erişim token'ını `Authorization: Bearer ...` başlığına ekler.
/// - Sunucu 401 dönerse refresh token ile oturumu bir kez yeniler ve isteği tekrarlar.
///   403'te de bir kez yeniler: e-posta başka bir telefonda doğrulandıysa eski token'da bu bilgi yoktur.
/// - Türkçe karakterler bozulmasın diye yanıtı UTF-8 olarak çözer.
class ApiIstemci {
  ApiIstemci._();

  /// Uygulamada tek bir istemci kullanılır.
  static final ApiIstemci ornek = ApiIstemci._();

  // Geliştirirken uygulamanın hangi adrese bağlanmaya çalıştığı da yazılır; yayın derlemesinde yazılmaz.
  static const String _ulasilamadi = kDebugMode
      ? 'Sunucuya ulaşılamadı ($apiTaban). İnternet bağlantını kontrol et; adres bilgisayarındaki API ise '
          'dotnet run ile çalışıyor mu bak.'
      : 'Sunucuya ulaşılamadı. İnternet bağlantını kontrol edip tekrar dene.';

  /// Sunucu süre bildirmezse çok fazla denemeden sonra beklenecek süre (API'deki sınır penceresi 1 dakika).
  static const int _varsayilanBekleme = 60;

  final http.Client _http = http.Client();
  final TokenDeposu _depo = TokenDeposu();

  /// Aynı anda birkaç istek 401 alırsa oturum bir kez yenilenir, diğerleri bu işlemi bekler.
  Future<bool>? _suankiYenileme;

  Future<dynamic> get(String yol) => _gonder('GET', yol);

  /// [ekBasliklar]: ör. plan oluştururken "Idempotency-Key".
  Future<dynamic> post(
    String yol, {
    Object? govde,
    bool yetkili = true,
    Map<String, String>? ekBasliklar,
  }) =>
      _gonder('POST', yol, govde: govde, yetkili: yetkili, ekBasliklar: ekBasliklar);

  Future<dynamic> put(String yol, {Object? govde}) => _gonder('PUT', yol, govde: govde);

  Future<dynamic> delete(String yol) => _gonder('DELETE', yol);

  /// Dosya gönderir (multipart/form-data): [alanAdi] dosyanın, [alanlar] diğer form alanlarının adıdır.
  /// Oturum yenileme ve hata çevirisi diğer isteklerle aynıdır; bekleme süresi [zamanAsimi] kadardır.
  Future<dynamic> dosyaGonder(
    String yol, {
    required List<int> bayt,
    required String alanAdi,
    required String dosyaAdi,
    Map<String, String> alanlar = const {},
    Duration zamanAsimi = istekZamanAsimi,
    bool tekrarMi = false,
  }) async {
    final istek = http.MultipartRequest('POST', Uri.parse('$apiTaban$yol'))
      ..headers['Accept'] = 'application/json'
      ..fields.addAll(alanlar)
      ..files.add(http.MultipartFile.fromBytes(alanAdi, bayt, filename: dosyaAdi));
    final token = await _depo.erisimTokeni();
    if (token != null) istek.headers['Authorization'] = 'Bearer $token';

    final yanit = await _cevir(() async => http.Response.fromStream(await _http.send(istek)), zamanAsimi);

    final yenilenebilir = yanit.statusCode == 401 || yanit.statusCode == 403;
    if (yenilenebilir && !tekrarMi && await _oturumuYenile()) {
      // Çok parçalı istek bir kez gönderilebilir: yenisi kurulur.
      return dosyaGonder(
        yol,
        bayt: bayt,
        alanAdi: alanAdi,
        dosyaAdi: dosyaAdi,
        alanlar: alanlar,
        zamanAsimi: zamanAsimi,
        tekrarMi: true,
      );
    }

    final veri = _jsonCoz(yanit);
    if (yanit.statusCode >= 200 && yanit.statusCode < 300) return veri;
    throw ApiHatasi(
      _hataMesaji(veri, yanit.statusCode),
      durumKodu: yanit.statusCode,
      bekleSaniye: _bekleSuresi(yanit, veri),
    );
  }

  Future<dynamic> _gonder(
    String metot,
    String yol, {
    Object? govde,
    bool yetkili = true,
    bool tekrarMi = false,
    Map<String, String>? ekBasliklar,
  }) async {
    final basliklar = <String, String>{'Accept': 'application/json', ...?ekBasliklar};
    if (govde != null) {
      basliklar['Content-Type'] = 'application/json; charset=utf-8';
    }
    if (yetkili) {
      final token = await _depo.erisimTokeni();
      if (token != null) basliklar['Authorization'] = 'Bearer $token';
    }

    final yanit = await _istekAt(
      metot,
      Uri.parse('$apiTaban$yol'),
      basliklar,
      govde == null ? null : jsonEncode(govde),
    );

    // Erişim token'ının süresi dolmuş (401) ya da içindeki bilgi eskimiş (403) olabilir:
    // bir kez yenileyip aynı isteği tekrarla.
    final yenilenebilir = yanit.statusCode == 401 || yanit.statusCode == 403;
    if (yenilenebilir && yetkili && !tekrarMi && await _oturumuYenile()) {
      return _gonder(metot, yol, govde: govde, yetkili: yetkili, tekrarMi: true, ekBasliklar: ekBasliklar);
    }

    final veri = _jsonCoz(yanit);
    if (yanit.statusCode >= 200 && yanit.statusCode < 300) return veri;
    throw ApiHatasi(
      _hataMesaji(veri, yanit.statusCode),
      durumKodu: yanit.statusCode,
      bekleSaniye: _bekleSuresi(yanit, veri),
    );
  }

  /// Kaç saniye sonra tekrar denenebileceği: önce Retry-After başlığı, sonra gövdedeki bekleSaniye.
  /// 429'da ikisi de yoksa 60 saniye; diğer hatalarda süre bildirilmediyse null (geri sayım yok).
  int? _bekleSuresi(http.Response yanit, dynamic veri) {
    final baslik = int.tryParse(yanit.headers['retry-after'] ?? '');
    if (baslik != null && baslik > 0) return baslik;
    if (veri is Map<String, dynamic>) {
      final govdedeki = veri['bekleSaniye'];
      if (govdedeki is int && govdedeki > 0) return govdedeki;
    }
    return yanit.statusCode == 429 ? _varsayilanBekleme : null;
  }

  /// İsteği gönderir; zaman aşımı ve bağlantı hatalarını Türkçe [ApiHatasi]'na çevirir.
  Future<http.Response> _istekAt(
    String metot,
    Uri adres,
    Map<String, String> basliklar,
    String? govde,
  ) {
    return _cevir(
      () => switch (metot) {
        'GET' => _http.get(adres, headers: basliklar),
        'POST' => _http.post(adres, headers: basliklar, body: govde),
        'PUT' => _http.put(adres, headers: basliklar, body: govde),
        'DELETE' => _http.delete(adres, headers: basliklar),
        _ => throw ArgumentError.value(metot, 'metot'),
      },
      istekZamanAsimi,
    );
  }

  /// İsteği [sure] kadar bekler; zaman aşımı ve bağlantı hatalarını Türkçe [ApiHatasi]'na çevirir.
  Future<http.Response> _cevir(Future<http.Response> Function() istek, Duration sure) async {
    try {
      return await istek().timeout(sure);
    } on TimeoutException {
      throw const ApiHatasi('Sunucu zamanında yanıt vermedi. Bağlantını kontrol edip tekrar dene.');
    } on IOException {
      throw const ApiHatasi(_ulasilamadi);
    } on http.ClientException {
      throw const ApiHatasi(_ulasilamadi);
    }
  }

  /// Refresh token ile yeni bir token çifti alır. Başarılıysa true döner.
  Future<bool> _oturumuYenile() {
    return _suankiYenileme ??= _yenile().whenComplete(() {
      _suankiYenileme = null;
    });
  }

  Future<bool> _yenile() async {
    final refreshToken = await _depo.yenilemeTokeni();
    if (refreshToken == null) return false;

    try {
      final yanit = await _istekAt(
        'POST',
        Uri.parse('$apiTaban/api/auth/yenile'),
        {'Accept': 'application/json', 'Content-Type': 'application/json; charset=utf-8'},
        jsonEncode({'refreshToken': refreshToken}),
      );

      if (yanit.statusCode != 200) {
        // Refresh token geçersiz ya da süresi dolmuş: telefondaki oturumu sil.
        if (yanit.statusCode == 401) await _depo.temizle();
        return false;
      }

      final veri = _jsonCoz(yanit);
      if (veri is! Map<String, dynamic>) return false;
      await _depo.kaydet(veri['accessToken'] as String, veri['refreshToken'] as String);
      return true;
    } on ApiHatasi {
      // Ağ hatası: oturumu silmiyoruz, bağlantı gelince tekrar denenebilir.
      return false;
    }
  }

  /// Yanıt gövdesini UTF-8 olarak çözüp JSON'a çevirir. Boş ya da JSON olmayan gövde için null.
  dynamic _jsonCoz(http.Response yanit) {
    if (yanit.bodyBytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(yanit.bodyBytes));
    } on FormatException {
      return null;
    }
  }

  /// Sunucunun hata yanıtından kullanıcıya gösterilecek mesajı çıkarır.
  String _hataMesaji(dynamic veri, int durumKodu) {
    if (veri is Map<String, dynamic>) {
      // Bizim uçlarımız: {"mesaj": "..."}
      final mesaj = veri['mesaj'];
      if (mesaj is String && mesaj.isNotEmpty) return mesaj;

      // ASP.NET form doğrulama hataları: {"errors": {"Sifre": ["..."]}}
      final hatalar = veri['errors'];
      if (hatalar is Map) {
        final satirlar = <String>[
          for (final deger in hatalar.values)
            if (deger is List) ...deger.map((e) => e.toString()) else deger.toString(),
        ];
        if (satirlar.isNotEmpty) return satirlar.join('\n');
      }
    }

    return switch (durumKodu) {
      400 => 'Gönderilen bilgilerde bir sorun var.',
      401 => 'Oturumun süresi doldu. Tekrar giriş yap.',
      403 => 'Bu işlem için yetkin yok.',
      404 => 'İstenen kayıt bulunamadı.',
      429 => 'Çok fazla deneme yaptın. Bir dakika bekleyip tekrar dene.',
      >= 500 => 'Sunucuda bir hata oluştu. Biraz sonra tekrar dene.',
      _ => 'Beklenmeyen bir hata oluştu ($durumKodu).',
    };
  }
}
