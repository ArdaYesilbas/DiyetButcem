import 'package:diyetbutcem/bilesenler/hata_kutusu.dart';
import 'package:diyetbutcem/modeller/profil.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/profil_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/ekran_hali.dart';
import 'package:flutter/material.dart';

/// Alerji seçimi. Alerji sağlık verisi olduğu için (KVKK) önce açık rıza alınır; rıza kutusu
/// işaretlenmeden alerjen seçilemez. Rıza kaldırılıp kaydedilirse kayıtlı alerjiler silinir.
/// Kaydedince güncel profille geri döner (Navigator.pop).
class AlerjenEkrani extends StatefulWidget {
  const AlerjenEkrani({super.key, required this.profil});

  final Profil profil;

  @override
  State<AlerjenEkrani> createState() => _AlerjenEkraniState();
}

class _AlerjenEkraniState extends State<AlerjenEkrani> {
  final _servis = ProfilServisi();

  EkranHali _hal = EkranHali.yukleniyor;
  String _yuklemeHatasi = '';
  List<Alerjen> _secenekler = const [];

  late final Set<int> _secili = {for (final alerjen in widget.profil.alerjenler) alerjen.alerjenId};
  late bool _riza = widget.profil.alerjiOnayi || widget.profil.alerjenler.isNotEmpty;

  bool _kaydediliyor = false;
  String? _hataMesaji;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final secenekler = await _servis.alerjenSecenekleri();
      if (!mounted) return;
      setState(() {
        _secenekler = secenekler;
        _hal = EkranHali.hazir;
      });
    } on ApiHatasi catch (hata) {
      _yuklemeHatasiGoster(hata.mesaj);
    } catch (_) {
      _yuklemeHatasiGoster('Beklenmeyen bir hata oluştu. Tekrar dene.');
    }
  }

  void _yuklemeHatasiGoster(String mesaj) {
    if (!mounted) return;
    setState(() {
      _hal = EkranHali.hata;
      _yuklemeHatasi = mesaj;
    });
  }

  void _rizaDegisti(bool? deger) {
    setState(() {
      _riza = deger ?? false;
      _hataMesaji = null;
      // Rıza yoksa alerji bilgisi tutulamaz: seçimler temizlenir.
      if (!_riza) _secili.clear();
    });
  }

  void _alerjenDegisti(int alerjenId, bool? secildi) {
    setState(() {
      if (secildi ?? false) {
        _secili.add(alerjenId);
      } else {
        _secili.remove(alerjenId);
      }
    });
  }

  Future<void> _kaydet() async {
    if (_kaydediliyor) return;
    setState(() {
      _kaydediliyor = true;
      _hataMesaji = null;
    });

    try {
      final profil = await _servis.alerjenleriKaydet(_secili.toList(), acikRiza: _riza);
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
    return Scaffold(
      appBar: AppBar(title: const Text('Alerjiler')),
      body: SafeArea(
        child: switch (_hal) {
          EkranHali.yukleniyor => const Center(child: CircularProgressIndicator()),
          EkranHali.hata => _YuklemeHatasi(
              mesaj: _yuklemeHatasi,
              tekrarDene: () {
                setState(() => _hal = EkranHali.yukleniyor);
                _yukle();
              },
            ),
          EkranHali.hazir => _icerik(context),
        },
      ),
    );
  }

  Widget _icerik(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    final kayitliAlerjiSilinecek = !_riza && widget.profil.alerjenler.isNotEmpty;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Text(
                  'Alerjin olan besin gruplarını seç. Planın bu alerjenleri içeren besinler '
                  'olmadan hazırlanır.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: renkler.secondaryContainer,
                child: CheckboxListTile(
                  value: _riza,
                  onChanged: _kaydediliyor ? null : _rizaDegisti,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    'Alerji bilgilerimin saklanmasına ve planlarım hazırlanırken kullanılmasına '
                    'açık rıza veriyorum.',
                  ),
                  subtitle: const Text(
                    'Alerji bilgisi sağlık verisidir (KVKK). Yalnızca planından alerjenli besinleri '
                    'çıkarmak için kullanılır. Rızanı istediğin zaman kaldırabilirsin; kaldırıp '
                    'kaydedersen alerji bilgilerin silinir.',
                  ),
                ),
              ),
              if (!_riza)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Text(
                    kayitliAlerjiSilinecek
                        ? 'Kaydedersen kayıtlı alerjilerin silinecek.'
                        : 'Alerjen seçebilmek için önce yukarıdaki kutuyu işaretle.',
                    style: TextStyle(color: renkler.onSurfaceVariant),
                  ),
                ),
              for (final alerjen in _secenekler)
                CheckboxListTile(
                  value: _secili.contains(alerjen.alerjenId),
                  onChanged: (!_riza || _kaydediliyor)
                      ? null
                      : (secildi) => _alerjenDegisti(alerjen.alerjenId, secildi),
                  title: Text(alerjen.ad),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_hataMesaji != null) ...[
                HataKutusu(mesaj: _hataMesaji!),
                const SizedBox(height: 12),
              ],
              FilledButton(
                style: anaButonStili,
                onPressed: _kaydediliyor ? null : _kaydet,
                child: _kaydediliyor
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Text(_secili.isEmpty ? 'Alerjim yok, kaydet' : 'Kaydet (${_secili.length})'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _YuklemeHatasi extends StatelessWidget {
  const _YuklemeHatasi({required this.mesaj, required this.tekrarDene});

  final String mesaj;
  final VoidCallback tekrarDene;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(mesaj, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: anaButonStili,
              onPressed: tekrarDene,
              icon: const Icon(Icons.refresh),
              label: const Text('Tekrar dene'),
            ),
          ],
        ),
      ),
    );
  }
}
