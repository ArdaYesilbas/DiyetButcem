import 'package:diyetbutcem/bilesenler/hata_kutusu.dart';
import 'package:diyetbutcem/ekranlar/besin_sec_ekrani.dart';
import 'package:diyetbutcem/modeller/besin.dart';
import 'package:diyetbutcem/modeller/liste.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/bicim.dart';
import 'package:flutter/material.dart';

/// Kalem düzenleme ekranının sonucu: yeni hâli ya da silindi.
class KalemSonucu {
  const KalemSonucu.kaydedildi(ListeKalemi this.kalem) : silindi = false;
  const KalemSonucu.silindi()
      : kalem = null,
        silindi = true;

  final ListeKalemi? kalem;
  final bool silindi;
}

/// Listedeki bir kalemi ekleme ya da düzenleme: besin, miktar, ölçü, öğün ve "veya" seçeneği.
class KalemDuzenleEkrani extends StatefulWidget {
  const KalemDuzenleEkrani({
    super.key,
    required this.besinler,
    required this.ogun,
    this.kalem,
    this.secenekSayisi = 0,
  });

  final List<Besin> besinler;

  /// Yeni kalemin öğünü; var olan kalemde kalemin kendi öğünü kullanılır.
  final String ogun;

  /// Düzenlenen kalem; yeni kalemde null.
  final ListeKalemi? kalem;

  /// Bu öğünde şu an kullanılan seçenek grubu sayısı (yeni grup açmak için bir fazlası gösterilir).
  final int secenekSayisi;

  @override
  State<KalemDuzenleEkrani> createState() => _KalemDuzenleEkraniState();
}

class _KalemDuzenleEkraniState extends State<KalemDuzenleEkrani> {
  static const String _gram = 'g';

  final _formAnahtari = GlobalKey<FormState>();
  late final ListeKalemi? _ilk = widget.kalem;
  late Besin? _besin = _besinBul(widget.kalem?.besinId);
  late final TextEditingController _miktar = TextEditingController(text: _sayiMetni(widget.kalem?.miktar));
  late final TextEditingController _elleGram = TextEditingController(text: _sayiMetni(widget.kalem?.gram));
  late String _birim = _ilkBirim();
  late String _ogun = widget.kalem?.ogun ?? widget.ogun;
  late int _secenek = widget.kalem?.secenekNo ?? 0;
  String? _hata;

  @override
  void dispose() {
    _miktar.dispose();
    _elleGram.dispose();
    super.dispose();
  }

  static String _sayiMetni(double? sayi) => sayi == null ? '' : sayiYaz(sayi);

  Besin? _besinBul(int? id) {
    if (id == null) return null;
    for (final besin in widget.besinler) {
      if (besin.besinId == id) return besin;
    }
    return null;
  }

  /// Kalemin ölçüsü; yoksa besinin ilk ev ölçüsü, o da yoksa gram.
  String _ilkBirim() {
    final birim = widget.kalem?.birim;
    if (birim != null && birim.trim().isNotEmpty) {
      final sade = birim.trim().toLowerCase();
      return const ['g', 'gr', 'gram', 'ml'].contains(sade) ? _gram : olcuAdi(birim.trim());
    }
    final besin = _besin;
    if (besin != null && widget.kalem?.miktar != null && besin.olculer.isNotEmpty) {
      return olcuAdi(besin.olculer.first.birim);
    }
    return _gram;
  }

  /// Ölçü seçenekleri: gram, besinin ev ölçüleri ve (listede başka bir ölçü yazıyorsa) o ölçü.
  List<String> get _birimler {
    final birimler = <String>[_gram, for (final olcu in _besin?.olculer ?? const <BesinOlcu>[]) olcuAdi(olcu.birim)];
    if (!birimler.contains(_birim)) birimler.add(_birim);
    return birimler;
  }

  /// Miktar ve ölçüden hesaplanan gram; ölçü besinde tanımlı değilse null (gram elle girilir).
  double? get _hesaplananGram {
    final miktar = sayiOku(_miktar.text);
    final besin = _besin;
    if (miktar == null || miktar <= 0) return null;
    if (_birim == _gram) return miktar;
    if (besin == null) return null;
    return besin.gramHesapla(miktar, _birim);
  }

  bool get _gramElleGirilir => _birim != _gram && _hesaplananGram == null && sayiOku(_miktar.text) != null;

  Future<void> _besinSec() async {
    final secilen = await Navigator.push<Besin>(
      context,
      MaterialPageRoute(
        builder: (_) => BesinSecEkrani(
          besinler: widget.besinler,
          ilkArama: _besin == null ? _aramaIpucu() : '',
        ),
      ),
    );
    if (secilen == null || !mounted) return;
    setState(() {
      _besin = secilen;
      _hata = null;
      // Yeni besinde eski ölçü yoksa ilk ev ölçüsüne (yoksa grama) geçilir.
      final olcular = secilen.olculer.map((o) => olcuAdi(o.birim)).toList();
      if (_birim != _gram && !olcular.contains(_birim)) {
        _birim = olcular.isNotEmpty ? olcular.first : _gram;
      }
    });
  }

  /// Eşleşmemiş kalemde arama kutusuna listedeki metnin son sözcüğü yazılır ("1 kase yoğurt" → "yoğurt").
  String _aramaIpucu() {
    final sozcukler = (widget.kalem?.hamMetin ?? '').split(RegExp(r'\s+')).where((s) => s.length > 2).toList();
    return sozcukler.isEmpty ? '' : sozcukler.last;
  }

  void _kaydet() {
    final besin = _besin;
    if (besin == null) {
      setState(() => _hata = 'Bir besin seç.');
      return;
    }
    if (!_formAnahtari.currentState!.validate()) return;

    final miktar = sayiOku(_miktar.text)!;
    final gram = _hesaplananGram ?? sayiOku(_elleGram.text);
    if (gram == null || gram <= 0 || gram > 5000) {
      setState(() => _hata = 'Gramı hesaplanamadı. Ölçüyü değiştir ya da gramı yaz.');
      return;
    }

    // Diyetisyenin listesindeki yazı korunur. Miktar ya da ölçü değiştiyse, ya da besin başka bir besinle
    // değiştirildiyse yazı yeni hâlinden oluşturulur.
    final ilk = _ilk;
    final birimMetni = _birim == _gram ? 'g' : _birim;
    final hamMetin = (ilk != null &&
            (ilk.besinId == null || ilk.besinId == besin.besinId) &&
            ilk.miktar == miktar &&
            (ilk.birim ?? _gram) == birimMetni)
        ? ilk.hamMetin
        : '${sayiYaz(miktar)} $birimMetni ${besin.ad}';

    Navigator.pop(
      context,
      KalemSonucu.kaydedildi(
        ListeKalemi(
          listeKalemiId: ilk?.listeKalemiId,
          ogun: _ogun,
          hamMetin: hamMetin.length > 200 ? hamMetin.substring(0, 200) : hamMetin,
          besinId: besin.besinId,
          besinAd: besin.ad,
          miktar: miktar,
          birim: birimMetni,
          gram: double.parse(gram.toStringAsFixed(1)),
          secenekNo: _secenek,
        ),
      ),
    );
  }

  Future<void> _sil() async {
    final eminMi = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Listeden silinsin mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    if (eminMi != true || !mounted) return;
    Navigator.pop(context, const KalemSonucu.silindi());
  }

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    final ilk = _ilk;
    final besin = _besin;
    final hesap = _hesaplananGram;
    final secenekSayisi = widget.secenekSayisi + (_secenek > widget.secenekSayisi ? 0 : 1);

    return Scaffold(
      appBar: AppBar(
        title: Text(ilk == null ? 'Besin ekle' : 'Besini düzenle'),
        actions: [
          if (ilk != null)
            IconButton(tooltip: 'Listeden sil', onPressed: _sil, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formAnahtari,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (ilk != null && ilk.hamMetin.isNotEmpty) ...[
                Text('Listede yazan', style: Theme.of(context).textTheme.labelMedium),
                const SizedBox(height: 4),
                Text(ilk.hamMetin, style: Theme.of(context).textTheme.bodyLarge),
                const SizedBox(height: 16),
              ],
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: Icon(besin == null ? Icons.help_outline : Icons.restaurant, color: renkler.primary),
                  title: Text(besin?.ad ?? 'Besin seç'),
                  subtitle: Text(besin == null ? 'Listedeki besine en yakın olanı seç' : besin.grup),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _besinSec,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _miktar,
                      decoration: const InputDecoration(labelText: 'Miktar', border: OutlineInputBorder()),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (deger) {
                        final sayi = sayiOku(deger ?? '');
                        if (sayi == null || sayi <= 0) return 'Miktar yaz.';
                        if (sayi > 10000) return 'Çok büyük.';
                        return null;
                      },
                      onChanged: (_) => setState(() => _hata = null),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('birim-${besin?.besinId}'),
                      initialValue: _birim,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Ölçü', border: OutlineInputBorder()),
                      items: [
                        for (final birim in _birimler)
                          DropdownMenuItem(value: birim, child: Text(birim == _gram ? 'gram (g)' : birim)),
                      ],
                      onChanged: (secilen) => setState(() {
                        _birim = secilen ?? _gram;
                        _hata = null;
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (hesap != null)
                Text('= ${gramYaz(hesap)}', style: Theme.of(context).textTheme.titleMedium)
              else if (_gramElleGirilir) ...[
                Text(
                  'Bu ölçünün gramı bilinmiyor. Gramını yaz ya da başka bir ölçü seç.',
                  style: TextStyle(color: renkler.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _elleGram,
                  decoration: const InputDecoration(labelText: 'Toplam gram', border: OutlineInputBorder()),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() => _hata = null),
                ),
              ],
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _ogun,
                decoration: const InputDecoration(labelText: 'Öğün', border: OutlineInputBorder()),
                items: [for (final ogun in ogunler) DropdownMenuItem(value: ogun, child: Text(ogunAdi(ogun)))],
                onChanged: (secilen) => setState(() => _ogun = secilen ?? _ogun),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: _secenek,
                decoration: const InputDecoration(
                  labelText: '"Veya" seçeneği',
                  border: OutlineInputBorder(),
                  helperText: 'Aynı gruptaki kalemler birbirinin yerine geçer; plan her gün birini seçer.',
                  helperMaxLines: 2,
                ),
                items: [
                  const DropdownMenuItem(value: 0, child: Text('Yok, her gün yenir')),
                  for (var no = 1; no <= secenekSayisi; no++)
                    DropdownMenuItem(value: no, child: Text('${secenekAdi(no)} grubu')),
                ],
                onChanged: (secilen) => setState(() => _secenek = secilen ?? 0),
              ),
              if (_hata != null) ...[
                const SizedBox(height: 16),
                HataKutusu(mesaj: _hata!),
              ],
              const SizedBox(height: 24),
              FilledButton(style: anaButonStili, onPressed: _kaydet, child: const Text('Tamam')),
            ],
          ),
        ),
      ),
    );
  }
}
