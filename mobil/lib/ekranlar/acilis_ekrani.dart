import 'package:diyetbutcem/ekranlar/giris_ekrani.dart';
import 'package:diyetbutcem/ekranlar/yonlendirme.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/kimlik_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/ekran_hali.dart';
import 'package:flutter/material.dart';

/// Uygulama açılınca telefondaki oturumu kontrol eder: oturum yoksa giriş ekranına,
/// varsa ana ekrana geçer. E-posta henüz doğrulanmadıysa önce doğrulama ekranı açılır.
class AcilisEkrani extends StatefulWidget {
  const AcilisEkrani({super.key});

  @override
  State<AcilisEkrani> createState() => _AcilisEkraniState();
}

class _AcilisEkraniState extends State<AcilisEkrani> {
  final _kimlik = KimlikServisi();

  EkranHali _hal = EkranHali.yukleniyor;
  String _hataMesaji = '';

  @override
  void initState() {
    super.initState();
    _oturumuKontrolEt();
  }

  Future<void> _oturumuKontrolEt() async {
    try {
      final kullanici = await _kimlik.mevcutKullanici();
      if (!mounted) return;
      if (kullanici == null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const GirisEkrani()),
        );
      } else {
        oturumEkraninaGec(context, kullanici);
      }
    } on ApiHatasi catch (hata) {
      _hataGoster(hata.mesaj);
    } catch (_) {
      _hataGoster('Beklenmeyen bir hata oluştu. Tekrar dene.');
    }
  }

  void _hataGoster(String mesaj) {
    if (!mounted) return;
    setState(() {
      _hal = EkranHali.hata;
      _hataMesaji = mesaj;
    });
  }

  void _tekrarDene() {
    setState(() => _hal = EkranHali.yukleniyor);
    _oturumuKontrolEt();
  }

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.eco, size: 72, color: renkler.primary),
                const SizedBox(height: 12),
                Text('DiyetBütçem', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 32),
                if (_hal == EkranHali.yukleniyor)
                  const CircularProgressIndicator()
                else ...[
                  Text(_hataMesaji, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: anaButonStili,
                    onPressed: _tekrarDene,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tekrar dene'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
