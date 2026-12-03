import 'dart:async';

/// Çok fazla denemeden (429) sonra ekranda gösterilen mesaj.
String bekleMesaji(int saniye) =>
    'Çok fazla deneme yaptın. $saniye saniye sonra tekrar deneyebilirsin.';

/// Buton üzerindeki kısa süre: "42 sn", "5 dk", "3 sa".
/// Günlük kod sınırında bekleme saatlerce sürebilir; saniye olarak yazmak okunmaz.
String sureYaz(int saniye) {
  if (saniye < 120) return '$saniye sn';
  if (saniye < 7200) return '${(saniye / 60).ceil()} dk';
  return '${(saniye / 3600).ceil()} sa';
}

/// Çok fazla denemeden sonra geri sayım yapar. Her saniye [degisti]'yi çağırır;
/// ekran bunu setState ile yeniden çizer. Ekran kapanırken [kapat] çağrılmalı.
class BeklemeSayaci {
  BeklemeSayaci(this.degisti);

  final void Function() degisti;
  Timer? _zamanlayici;
  int _kalan = 0;

  int get kalanSaniye => _kalan;

  bool get bekliyor => _kalan > 0;

  void baslat(int saniye) {
    _zamanlayici?.cancel();
    _kalan = saniye;
    degisti();
    _zamanlayici = Timer.periodic(const Duration(seconds: 1), (zamanlayici) {
      _kalan--;
      if (_kalan <= 0) {
        _kalan = 0;
        zamanlayici.cancel();
      }
      degisti();
    });
  }

  void kapat() => _zamanlayici?.cancel();
}
