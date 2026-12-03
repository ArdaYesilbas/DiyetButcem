import 'package:diyetbutcem/ekranlar/ana_ekran.dart';
import 'package:diyetbutcem/ekranlar/dogrulama_ekrani.dart';
import 'package:diyetbutcem/ekranlar/giris_ekrani.dart';
import 'package:diyetbutcem/modeller/kullanici.dart';
import 'package:flutter/material.dart';

/// Oturum açıldıktan sonra gidilecek ekran: e-posta doğrulanmışsa ana ekran, değilse doğrulama ekranı.
/// Önceki ekranlar kaldırılır; geri tuşuyla giriş ya da kayıt ekranına dönülmez.
///
/// [kodGonderildi]: kayıttan hemen sonra sunucu kodu zaten göndermiştir; doğrulama ekranı
/// "Kodu tekrar gönder" butonunu 60 saniye kapalı tutar.
void oturumEkraninaGec(
  BuildContext context,
  Kullanici kullanici, {
  String? karsilamaMesaji,
  bool kodGonderildi = false,
}) {
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(
      builder: (_) => kullanici.epostaDogrulandi
          ? AnaEkran(kullanici: kullanici, karsilamaMesaji: karsilamaMesaji)
          : DogrulamaEkrani(kullanici: kullanici, kodGonderildi: kodGonderildi),
    ),
    (_) => false,
  );
}

/// Çıkıştan ya da oturumun süresi dolduktan sonra: bütün ekranlar kapanır, giriş ekranı açılır.
void girisEkraninaDon(BuildContext context) {
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => const GirisEkrani()),
    (_) => false,
  );
}
