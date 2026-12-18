import 'package:diyetbutcem/bilesenler/hata_kutusu.dart';
import 'package:diyetbutcem/ekranlar/kalem_duzenle_ekrani.dart';
import 'package:diyetbutcem/modeller/besin.dart';
import 'package:diyetbutcem/modeller/liste.dart';
import 'package:diyetbutcem/modeller/profil.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/besin_servisi.dart';
import 'package:diyetbutcem/servisler/liste_servisi.dart';
import 'package:diyetbutcem/servisler/profil_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/bicim.dart';
import 'package:flutter/material.dart';

/// Diyet listesini düzenleme: başlık, diyet türü ve öğün öğün kalemler. Fotoğraftan okunmuş taslak da burada
/// düzeltilip kaydedilir. Kaydedince ya da silince true ile kapanır (Navigator.pop).
class ListeDuzenleEkrani extends StatefulWidget {
  const ListeDuzenleEkrani({
    super.key,
    required this.liste,
    this.uyarilar = const [],
    this.besinleriGetir,
    this.kaydet,
    this.profilGetir,
  });

  /// Düzenlenecek liste. [DiyetListesi.diyetListesiId] boşsa yeni listedir (elle ya da fotoğraftan).
  final DiyetListesi liste;

  /// Fotoğraftan okurken çıkan uyarılar ("2 kalem bulunamadı" gibi).
  final List<String> uyarilar;

  /// Testlerde sahte besin listesi vermek için. Verilmezse besinler sunucudan okunur.
  final Future<List<Besin>> Function()? besinleriGetir;

  /// Testlerde sunucuya gitmeden kaydetmek için. Verilmezse liste servisiyle kaydedilir.
  final Future<DiyetListesi> Function(DiyetListesi liste)? kaydet;

  /// Testlerde sahte profil vermek için. Verilmezse profil sunucudan okunur (sevmediğin besinler ve alerjilerin).
  final Future<Profil> Function()? profilGetir;

  @override
  State<ListeDuzenleEkrani> createState() => _ListeDuzenleEkraniState();
}

class _ListeDuzenleEkraniState extends State<ListeDuzenleEkrani> {
  late final TextEditingController _baslik = TextEditingController(text: widget.liste.baslik);
  late String? _diyetTuru = widget.liste.diyetTuru;
  late final List<ListeKalemi> _kalemler = [...widget.liste.kalemler];

  List<Besin>? _besinler;
  String? _besinHatasi;

  // Profildeki sevilmeyen, kesin kaçınılan besinler ve alerjenler: listede işaretlenir, planda değişir.
  Set<int> _sevmedikIdleri = const {};
  Set<int> _kesinIdleri = const {};
  Set<int> _alerjenIdleri = const {};

  bool _degisti = false;
  bool _kaydediliyor = false;
  String? _hataMesaji;

  bool get _yeni => widget.liste.diyetListesiId == null;

  @override
  void initState() {
    super.initState();
    // Fotoğraftan okunmuş liste henüz kaydedilmedi: çıkarken sorulsun.
    _degisti = _yeni && widget.liste.kalemler.isNotEmpty;
    _besinleriYukle();
    _profiliYukle();
  }

  @override
  void dispose() {
    _baslik.dispose();
    super.dispose();
  }

  /// İşaretler yalnızca bilgi içindir: profil gelmezse liste yine düzenlenir.
  Future<void> _profiliYukle() async {
    try {
      final profil = await (widget.profilGetir ?? ProfilServisi().getir)();
      if (!mounted) return;
      setState(() {
        _sevmedikIdleri = {
          for (final besin in profil.sevmedikler)
            if (!besin.kesin) besin.besinId,
        };
        _kesinIdleri = {
          for (final besin in profil.sevmedikler)
            if (besin.kesin) besin.besinId,
        };
        _alerjenIdleri = {for (final alerjen in profil.alerjenler) alerjen.alerjenId};
      });
    } catch (_) {
      // Profil okunamadı: kalemler işaretsiz görünür.
    }
  }

  /// Planda yerine başka besin gelecek kalemin notu: kesin kaçınılan, alerjen içeren ya da sevilmeyen besin.
  String? _planNotu(ListeKalemi kalem) {
    final id = kalem.besinId;
    if (id == null) return null;
    if (_kesinIdleri.contains(id)) return 'Kesin kaçındığın besin: planda yerine başka besin gelir';
    for (final besin in _besinler ?? const <Besin>[]) {
      if (besin.besinId != id) continue;
      for (final alerjen in besin.alerjenler) {
        if (_alerjenIdleri.contains(alerjen.alerjenId)) {
          return 'Alerjen (${alerjen.ad}): planda yerine başka besin gelir';
        }
      }
    }
    if (_sevmedikIdleri.contains(id)) return 'Sevmediğin besin: planda yerine başka besin gelir';
    return null;
  }

  Future<void> _besinleriYukle() async {
    try {
      final besinler = await (widget.besinleriGetir ?? BesinServisi().listele)();
      if (!mounted) return;
      setState(() {
        _besinler = besinler;
        _besinHatasi = null;
      });
    } on ApiHatasi catch (hata) {
      if (mounted) setState(() => _besinHatasi = hata.mesaj);
    } catch (_) {
      if (mounted) setState(() => _besinHatasi = 'Besinler yüklenemedi.');
    }
  }

  /// Öğündeki en büyük seçenek numarası (yeni "veya" grubu bunun bir fazlası olur).
  int _secenekSayisi(String ogun) =>
      _kalemler.where((k) => k.ogun == ogun).fold(0, (enBuyuk, k) => k.secenekNo > enBuyuk ? k.secenekNo : enBuyuk);

  Future<void> _kalemDuzenle({ListeKalemi? kalem, required String ogun}) async {
    final besinler = _besinler;
    if (besinler == null) {
      _mesajGoster(_besinHatasi ?? 'Besinler yükleniyor, birazdan tekrar dene.');
      if (_besinHatasi != null) _besinleriYukle();
      return;
    }

    final sonuc = await Navigator.push<KalemSonucu>(
      context,
      MaterialPageRoute(
        builder: (_) => KalemDuzenleEkrani(
          besinler: besinler,
          ogun: ogun,
          kalem: kalem,
          secenekSayisi: _secenekSayisi(kalem?.ogun ?? ogun),
        ),
      ),
    );
    if (sonuc == null || !mounted) return;

    setState(() {
      _degisti = true;
      _hataMesaji = null;
      final yer = kalem == null ? -1 : _kalemler.indexOf(kalem);
      if (sonuc.silindi) {
        if (yer >= 0) _kalemler.removeAt(yer);
      } else if (yer >= 0) {
        _kalemler[yer] = sonuc.kalem!;
      } else {
        _kalemler.add(sonuc.kalem!);
      }
    });
  }

  void _mesajGoster(String mesaj) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mesaj), behavior: SnackBarBehavior.floating));
  }

  Future<void> _kaydet() async {
    if (_kaydediliyor) return;
    final baslik = _baslik.text.trim();
    if (baslik.isEmpty) {
      setState(() => _hataMesaji = 'Listeye bir ad ver.');
      return;
    }
    if (_kalemler.isEmpty) {
      setState(() => _hataMesaji = 'Listede en az bir besin olmalı.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _kaydediliyor = true;
      _hataMesaji = null;
    });

    // Kalemler öğün sırasıyla gönderilir; sunucu sırayı buna göre yazar.
    final sirali = [
      for (final ogun in ogunler) ..._kalemler.where((k) => k.ogun == ogun),
    ];
    final liste = DiyetListesi(
      diyetListesiId: widget.liste.diyetListesiId,
      baslik: baslik.length > 100 ? baslik.substring(0, 100) : baslik,
      kaynak: widget.liste.kaynak,
      diyetTuru: _diyetTuru,
      kalemler: sirali,
    );

    try {
      await (widget.kaydet ?? ListeServisi().kaydet)(liste);
      if (!mounted) return;
      _degisti = false;
      Navigator.pop(context, true);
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

  Future<void> _sil() async {
    final id = widget.liste.diyetListesiId;
    if (id == null) return;
    final eminMi = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Liste silinsin mi?'),
        content: const Text('Bu listeden yaptığın planlar silinmez.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    if (eminMi != true || !mounted) return;

    setState(() => _kaydediliyor = true);
    try {
      await ListeServisi().sil(id);
      if (!mounted) return;
      _degisti = false;
      Navigator.pop(context, true);
    } on ApiHatasi catch (hata) {
      _hataGoster(hata.mesaj);
    }
  }

  /// Kaydedilmemiş değişiklik varken geri tuşuna basılırsa sorulur.
  Future<void> _cikmayiSor() async {
    final cik = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kaydetmeden çıkılsın mı?'),
        content: const Text('Listedeki değişiklikler kaybolacak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Kalsın')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Çık')),
        ],
      ),
    );
    if (cik != true || !mounted) return;
    _degisti = false;
    Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    final eksik = _kalemler.where((k) => !k.tamam).length;

    return PopScope<Object?>(
      canPop: !_degisti || _kaydediliyor,
      onPopInvokedWithResult: (cikti, _) {
        if (!cikti) _cikmayiSor();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_yeni ? 'Yeni liste' : 'Listeyi düzenle'),
          actions: [
            if (!_yeni)
              IconButton(
                tooltip: 'Listeyi sil',
                onPressed: _kaydediliyor ? null : _sil,
                icon: const Icon(Icons.delete_outline),
              ),
            // Uzun listede alttaki düğmeye inmeden kaydetmek için.
            IconButton(
              tooltip: 'Listeyi kaydet',
              onPressed: _kaydediliyor ? null : _kaydet,
              icon: const Icon(Icons.check),
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              for (final uyari in widget.uyarilar) ...[
                _UyariKutusu(mesaj: uyari),
                const SizedBox(height: 8),
              ],
              if (_besinHatasi != null) ...[
                HataKutusu(mesaj: '$_besinHatasi Listeyi düzenlemek için besinlerin yüklenmesi gerekiyor.'),
                TextButton.icon(
                  onPressed: _besinleriYukle,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Besinleri tekrar yükle'),
                ),
              ],
              const SizedBox(height: 8),
              TextField(
                controller: _baslik,
                enabled: !_kaydediliyor,
                maxLength: 100,
                decoration: alanGorunumu('Liste adı', Icons.title),
                onChanged: (_) {
                  if (!_degisti) setState(() => _degisti = true);
                },
              ),
              Text('Diyet türü', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                children: [
                  for (final tur in <String?>[null, ...diyetTurleri])
                    ChoiceChip(
                      label: Text(tur ?? 'Standart'),
                      selected: _diyetTuru == tur,
                      onSelected: _kaydediliyor
                          ? null
                          : (_) => setState(() {
                                _diyetTuru = tur;
                                _degisti = true;
                              }),
                    ),
                ],
              ),
              Text(
                'Vegan, vejetaryen ya da ketojenik listede besin değişirken yalnızca bu türe uygun besinler önerilir.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (eksik > 0) ...[
                const SizedBox(height: 12),
                _UyariKutusu(
                  mesaj: '$eksik satırın besini ya da miktarı eksik. Kırmızı satırlara dokunup en yakın besini ve '
                      'miktarı seç; tamamlanmayan satırlar plana alınmaz.',
                ),
              ],
              for (final ogun in ogunler) ..._ogunBolumu(context, ogun),
              if (_hataMesaji != null) ...[
                const SizedBox(height: 16),
                HataKutusu(mesaj: _hataMesaji!),
              ],
              const SizedBox(height: 24),
              FilledButton(
                style: anaButonStili,
                onPressed: _kaydediliyor ? null : _kaydet,
                child: _kaydediliyor
                    ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Text('Listeyi kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _ogunBolumu(BuildContext context, String ogun) {
    final renkler = Theme.of(context).colorScheme;
    final kalemler = _kalemler.where((k) => k.ogun == ogun).toList();
    return [
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(child: Text(ogunAdi(ogun), style: Theme.of(context).textTheme.titleMedium)),
          IconButton(
            tooltip: '${ogunAdi(ogun)} öğününe ekle',
            onPressed: _kaydediliyor ? null : () => _kalemDuzenle(ogun: ogun),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
      if (kalemler.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text('Bu öğünde besin yok', style: TextStyle(color: renkler.onSurfaceVariant)),
        ),
      for (final kalem in kalemler)
        Card(
          margin: const EdgeInsets.only(bottom: 6),
          child: ListTile(
            leading: kalem.secenekNo > 0
                ? CircleAvatar(radius: 14, child: Text(secenekAdi(kalem.secenekNo)))
                : null,
            title: Text(kalem.besinAd ?? kalem.hamMetin),
            subtitle: Text(
              _planNotu(kalem) == null ? _altMetin(kalem) : '${_altMetin(kalem)}\n${_planNotu(kalem)}',
              style: kalem.tamam ? null : TextStyle(color: renkler.error),
            ),
            isThreeLine: _planNotu(kalem) != null,
            trailing: kalem.tamam
                ? const Icon(Icons.chevron_right)
                : Icon(Icons.error_outline, color: renkler.error),
            onTap: _kaydediliyor ? null : () => _kalemDuzenle(kalem: kalem, ogun: ogun),
          ),
        ),
    ];
  }

  String _altMetin(ListeKalemi kalem) {
    if (kalem.besinId == null) return 'Besin seçilmedi · listede: ${kalem.hamMetin}';
    final gram = kalem.gram;
    if (gram == null) return 'Miktar eksik · listede: ${kalem.hamMetin}';
    final miktar = kalem.miktar;
    final birim = kalem.birim;
    final olcu = (miktar != null && birim != null && birim != 'g') ? '${sayiYaz(miktar)} $birim · ' : '';
    final veya = kalem.secenekNo > 0 ? ' · ${secenekAdi(kalem.secenekNo)} seçeneği' : '';
    return '$olcu${gramYaz(gram)}$veya';
  }
}

/// Sarı uyarı kutusu (hata değil, dikkat edilecek bilgi).
class _UyariKutusu extends StatelessWidget {
  const _UyariKutusu({required this.mesaj});

  final String mesaj;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: renkler.tertiaryContainer, borderRadius: BorderRadius.circular(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: renkler.onTertiaryContainer),
          const SizedBox(width: 8),
          Expanded(child: Text(mesaj, style: TextStyle(color: renkler.onTertiaryContainer))),
        ],
      ),
    );
  }
}
