import 'package:diyetbutcem/ekranlar/yonlendirme.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/kimlik_servisi.dart';
import 'package:flutter/material.dart';

/// "Google ile devam et" düğmesi. Giriş ve kayıt ekranlarında aynıdır: hesap yoksa açılır, varsa girilir.
/// Hata olursa [hataGoster] ile ekranın hata kutusunda gösterilir.
class GoogleDugmesi extends StatefulWidget {
  const GoogleDugmesi({super.key, required this.hataGoster, this.etkin = true});

  final ValueChanged<String> hataGoster;

  /// Ekran başka bir işle meşgulken (ör. e-postayla giriş sürerken) basılamaz.
  final bool etkin;

  @override
  State<GoogleDugmesi> createState() => _GoogleDugmesiState();
}

class _GoogleDugmesiState extends State<GoogleDugmesi> {
  bool _yukleniyor = false;

  Future<void> _girisYap() async {
    setState(() => _yukleniyor = true);
    try {
      final kullanici = await KimlikServisi().googleIleGiris();
      if (!mounted) return;
      if (kullanici == null) {
        setState(() => _yukleniyor = false);
        return;
      }
      oturumEkraninaGec(context, kullanici, karsilamaMesaji: 'Hoş geldin, ${kullanici.ad}!');
    } on ApiHatasi catch (hata) {
      _bitir(hata.mesaj);
    } catch (_) {
      _bitir('Google ile giriş yapılamadı. Tekrar dene.');
    }
  }

  void _bitir(String mesaj) {
    if (!mounted) return;
    setState(() => _yukleniyor = false);
    widget.hataGoster(mesaj);
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      onPressed: (!widget.etkin || _yukleniyor) ? null : _girisYap,
      icon: _yukleniyor
          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.account_circle_outlined),
      label: const Text('Google ile devam et'),
    );
  }
}
