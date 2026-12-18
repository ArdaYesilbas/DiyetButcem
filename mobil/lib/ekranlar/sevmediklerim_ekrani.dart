import 'package:diyetbutcem/bilesenler/hata_kutusu.dart';
import 'package:diyetbutcem/modeller/besin.dart';
import 'package:diyetbutcem/modeller/profil.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/besin_servisi.dart';
import 'package:diyetbutcem/servisler/profil_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/arama.dart';
import 'package:diyetbutcem/yardimcilar/ekran_hali.dart';
import 'package:flutter/material.dart';

/// Sevmediği besinlerin seçimi. Seçilen besinlerin yerine planda mümkünse aynı gruptan başka besin gelir.
/// "Kesin" işaretlenenler alerji gibi hiçbir planda yer almaz. Alerjiden farklı olarak bu bir tercihtir,
/// sağlık verisi değildir; rıza gerekmez.
///
/// Besinlerin hepsi bir kez yüklenir (yüz kadar); arama ve grup süzgeci telefonda yapılır, yazarken
/// sunucuya istek gitmez. Kaydedince güncel profille geri döner (Navigator.pop).
class SevmediklerimEkrani extends StatefulWidget {
  const SevmediklerimEkrani({super.key, required this.profil, this.besinleriGetir, this.kaydet});

  final Profil profil;

  /// Testlerde sahte besin listesi vermek için. Verilmezse besinler sunucudan okunur.
  final Future<List<Besin>> Function()? besinleriGetir;

  /// Testlerde sunucuya gitmeden kaydetmek için. Verilmezse profil servisiyle kaydedilir.
  final Future<Profil> Function(List<int> besinIdleri, List<int> kesinIdleri)? kaydet;

  @override
  State<SevmediklerimEkrani> createState() => _SevmediklerimEkraniState();
}

class _SevmediklerimEkraniState extends State<SevmediklerimEkrani> {
  final _aramaKutusu = TextEditingController();

  EkranHali _hal = EkranHali.yukleniyor;
  String _yuklemeHatasi = '';
  List<Besin> _besinler = const [];

  /// Seçilenler, eklenme sırasıyla. Profildekiler Türkçe alfabe sırasıyla başlar.
  late final Map<int, BesinOzet> _secili = {
    for (final besin in widget.profil.sevmedikler) besin.besinId: besin,
  };

  /// Kutuya yazılanın sadeleştirilmiş hâli ("Çİlek" -> "cilek"); boşsa arama yok.
  String _aranan = '';
  int? _grupId;

  bool _kaydediliyor = false;
  String? _hataMesaji;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  @override
  void dispose() {
    _aramaKutusu.dispose();
    super.dispose();
  }

  Future<void> _yukle() async {
    try {
      final besinler = await (widget.besinleriGetir ?? BesinServisi().listele)();
      if (!mounted) return;
      setState(() {
        _besinler = besinler;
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

  /// Gruplar, besinlerin geldiği listeden çıkarılır (ayrı istek gerekmez), veritabanındaki sırayla.
  List<MapEntry<int, String>> get _gruplar {
    final gruplar = <int, String>{};
    for (final besin in _besinler) {
      gruplar.putIfAbsent(besin.besinGrubuId, () => besin.grup);
    }
    return gruplar.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
  }

  /// Seçili gruptaki ve aramaya uyan besinler. Adı aranan sözcükle başlayanlar önce gelir;
  /// eşit olanlar sunucudan geldiği sırada (Türkçe alfabe) kalır.
  List<Besin> get _gorunenler {
    final grupta = [
      for (final besin in _besinler)
        if (_grupId == null || besin.besinGrubuId == _grupId) besin,
    ];
    if (_aranan.isEmpty) return grupta;

    final eslesen = <(Besin, int, int)>[];
    for (var i = 0; i < grupta.length; i++) {
      final sira = aramaSirasi(aramaMetni(grupta[i].ad), _aranan);
      if (sira >= 0) eslesen.add((grupta[i], sira, i));
    }
    eslesen.sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3));
    return [for (final e in eslesen) e.$1];
  }

  void _secimDegisti(Besin besin, bool secildi) {
    setState(() {
      _hataMesaji = null;
      if (secildi) {
        _secili[besin.besinId] = besin.ozet;
      } else {
        _secili.remove(besin.besinId);
      }
    });
  }

  /// Çipe dokununca besin kesin kaçınılacaklar arasına girer ya da çıkar.
  void _kesinDegistir(BesinOzet besin) {
    setState(() {
      _hataMesaji = null;
      _secili[besin.besinId] = besin.kesinIle(!besin.kesin);
    });
  }

  void _aramayiTemizle() {
    _aramaKutusu.clear();
    setState(() => _aranan = '');
  }

  Future<void> _kaydet() async {
    if (_kaydediliyor) return;
    setState(() {
      _kaydediliyor = true;
      _hataMesaji = null;
    });

    try {
      final idler = _secili.keys.toList();
      final kesinler = [for (final besin in _secili.values) if (besin.kesin) besin.besinId];
      final profil = await (widget.kaydet ?? ProfilServisi().sevmedikleriKaydet)(idler, kesinler);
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
      appBar: AppBar(title: const Text('Sevmediğin besinler')),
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
    final gorunenler = _gorunenler;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _aramaKutusu,
            enabled: !_kaydediliyor,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Besin ara (ör. brokoli)',
              border: const OutlineInputBorder(),
              suffixIcon: _aranan.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Aramayı temizle',
                      onPressed: _aramayiTemizle,
                      icon: const Icon(Icons.clear),
                    ),
            ),
            onChanged: (metin) => setState(() => _aranan = aramaMetni(metin)),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              for (final grup in [const MapEntry<int?, String>(null, 'Tümü'), ..._gruplar])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(grup.value),
                    selected: _grupId == grup.key,
                    onSelected: (_) => setState(() => _grupId = grup.key),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 8),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  'Seçtiğin besinlerin yerine planında mümkünse aynı gruptan başka bir besin gelir. Aşağıdaki '
                  'çiplerden birine dokunursan o besin "kesin" olur: alerji gibi hiçbir planda yer almaz.',
                  style: TextStyle(color: renkler.onSurfaceVariant),
                ),
              ),
              if (_secili.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final besin in _secili.values)
                        InputChip(
                          label: Text(besin.ad),
                          avatar: besin.kesin ? const Icon(Icons.block) : null,
                          showCheckmark: false,
                          selected: besin.kesin,
                          tooltip: besin.kesin ? 'Kesin: hiçbir planda yer almaz' : 'Dokun: kesin kaçın',
                          onSelected: _kaydediliyor ? null : (_) => _kesinDegistir(besin),
                          onDeleted: _kaydediliyor
                              ? null
                              : () => setState(() => _secili.remove(besin.besinId)),
                          deleteButtonTooltipMessage: 'Listeden çıkar',
                        ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  _aranan.isEmpty ? '${gorunenler.length} besin' : '${gorunenler.length} sonuç',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(color: renkler.onSurfaceVariant),
                ),
              ),
              const Divider(height: 1),
              if (gorunenler.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Aradığın besin listede yok. Başka bir adla dene.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: renkler.onSurfaceVariant),
                  ),
                ),
              for (final besin in gorunenler)
                CheckboxListTile(
                  value: _secili.containsKey(besin.besinId),
                  onChanged: _kaydediliyor ? null : (secildi) => _secimDegisti(besin, secildi ?? false),
                  title: Text(besin.ad),
                  subtitle: _grupId == null ? Text(besin.grup) : null,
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
                    : Text(_secili.isEmpty ? 'Sevmediğim besin yok, kaydet' : 'Kaydet (${_secili.length})'),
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
