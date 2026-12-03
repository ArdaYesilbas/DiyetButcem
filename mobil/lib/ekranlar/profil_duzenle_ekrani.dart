import 'package:diyetbutcem/bilesenler/hata_kutusu.dart';
import 'package:diyetbutcem/modeller/profil.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/profil_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/dogrulayicilar.dart';
import 'package:flutter/material.dart';

/// Ad soyad, bütçe ve dönemi düzenler. Kaydedince güncel profille geri döner (Navigator.pop).
class ProfilDuzenleEkrani extends StatefulWidget {
  const ProfilDuzenleEkrani({super.key, required this.profil});

  final Profil profil;

  @override
  State<ProfilDuzenleEkrani> createState() => _ProfilDuzenleEkraniState();
}

class _ProfilDuzenleEkraniState extends State<ProfilDuzenleEkrani> {
  final _formAnahtari = GlobalKey<FormState>();
  late final _adSoyad = TextEditingController(text: widget.profil.adSoyad);
  late final _butce = TextEditingController(text: _butceMetni(widget.profil.butce));
  late String _donem = widget.profil.donem;

  bool _kaydediliyor = false;
  String? _hataMesaji;

  /// Kayıtlı bütçe alana Türkçe yazımla gelir: 1500 → "1500", 1500.5 → "1500,50".
  static String _butceMetni(double? butce) {
    if (butce == null) return '';
    if (butce == butce.roundToDouble()) return butce.toStringAsFixed(0);
    return butce.toStringAsFixed(2).replaceAll('.', ',');
  }

  @override
  void dispose() {
    _adSoyad.dispose();
    _butce.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    if (_kaydediliyor) return;
    if (!_formAnahtari.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _kaydediliyor = true;
      _hataMesaji = null;
    });

    try {
      final profil = await ProfilServisi().guncelle(
        adSoyad: _adSoyad.text.trim(),
        butce: butceCoz(_butce.text),
        donem: _donem,
      );
      if (!mounted) return;
      Navigator.pop(context, profil);
    } on ApiHatasi catch (hata) {
      _hataGoster(hata.mesaj);
    } catch (_) {
      _hataGoster('Beklenmeyen bir hata oluştu. Tekrar dene.');
    }
  }

  void _hataGoster(String mesaj) {
    if (!mounted) return;
    setState(() {
      _kaydediliyor = false;
      _hataMesaji = mesaj;
    });
  }

  @override
  Widget build(BuildContext context) {
    final aylik = _donem == 'Ay';

    return Scaffold(
      appBar: AppBar(title: const Text('Bilgilerim ve bütçem')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formAnahtari,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _adSoyad,
                  decoration: alanGorunumu('Ad soyad', Icons.person_outline),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  enabled: !_kaydediliyor,
                  validator: adSoyadDogrula,
                ),
                const SizedBox(height: 24),
                Text(
                  'Planların hangi dönem için hazırlansın?',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'Hafta',
                      label: Text('Haftalık'),
                      icon: Icon(Icons.view_week_outlined),
                    ),
                    ButtonSegment(
                      value: 'Ay',
                      label: Text('Aylık'),
                      icon: Icon(Icons.calendar_month_outlined),
                    ),
                  ],
                  selected: {_donem},
                  onSelectionChanged: _kaydediliyor
                      ? null
                      : (secim) => setState(() => _donem = secim.first),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _butce,
                  decoration: alanGorunumu(
                    aylik ? 'Aylık bütçe' : 'Haftalık bütçe',
                    Icons.savings_outlined,
                  ).copyWith(
                    suffixText: '₺',
                    helperText: 'Ör. 1500 ya da 1.500,50. Boş bırakabilirsin.',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  enabled: !_kaydediliyor,
                  validator: butceDogrula,
                  onFieldSubmitted: (_) => _kaydet(),
                ),
                if (_hataMesaji != null) ...[
                  const SizedBox(height: 16),
                  HataKutusu(mesaj: _hataMesaji!),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  style: anaButonStili,
                  onPressed: _kaydediliyor ? null : _kaydet,
                  child: _kaydediliyor
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Text('Kaydet'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
