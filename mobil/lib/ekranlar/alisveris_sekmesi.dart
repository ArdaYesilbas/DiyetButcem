import 'package:diyetbutcem/ekranlar/yonlendirme.dart';
import 'package:diyetbutcem/modeller/alisveris.dart';
import 'package:diyetbutcem/modeller/plan.dart';
import 'package:diyetbutcem/servisler/alisveris_isaretleri.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/plan_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/bicim.dart';
import 'package:diyetbutcem/yardimcilar/ekran_hali.dart';
import 'package:diyetbutcem/yardimcilar/para.dart';
import 'package:flutter/material.dart';

/// Ana ekrandaki Alışveriş sekmesi: planın (ya da bir haftasının) besinleri, markette alınacak miktar ve tahmini
/// tutarla, market sırasına göre gruplanmış. Alınanlar işaretlenir; işaretler yalnızca telefonda durur.
class AlisverisSekmesi extends StatefulWidget {
  const AlisverisSekmesi({
    super.key,
    this.planId,
    this.planSecildi,
    this.planlariGetir,
    this.listeGetir,
    this.isaretler,
  });

  /// Gösterilecek plan (Planım'da açık olan); boşsa en yeni plan.
  final int? planId;

  /// Başka plan seçilince Planım da onu göstersin diye.
  final ValueChanged<int>? planSecildi;

  /// Planları ve alışveriş listesini getirir; boşsa sunucudan. Testlerde sahte veri vermek için.
  final Future<List<PlanOzet>> Function()? planlariGetir;
  final Future<AlisverisListesi> Function(int planId, int? hafta)? listeGetir;

  /// "Aldım" işaretlerinin deposu; boşsa telefonun deposu.
  final AlisverisIsaretleri? isaretler;

  @override
  State<AlisverisSekmesi> createState() => _AlisverisSekmesiState();
}

class _AlisverisSekmesiState extends State<AlisverisSekmesi> {
  final _servis = PlanServisi();
  late final AlisverisIsaretleri _isaretler = widget.isaretler ?? TelefondakiIsaretler();

  EkranHali _hal = EkranHali.yukleniyor;
  String _hataMesaji = '';
  List<PlanOzet> _planlar = const [];
  AlisverisListesi? _liste;

  /// Seçili hafta; boşsa bütün plan.
  int? _hafta;
  Set<int> _alinanlar = {};
  bool _mesgul = false;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<List<PlanOzet>> _planlariGetir() => (widget.planlariGetir ?? _servis.listele)();

  Future<AlisverisListesi> _listeGetir(int planId, int? hafta) =>
      widget.listeGetir?.call(planId, hafta) ?? _servis.alisveris(planId, hafta: hafta);

  /// Planları ve gösterilecek planın alışveriş listesini yükler.
  Future<void> _yukle({int? planId}) async {
    try {
      final planlar = await _planlariGetir();
      final istenen = planId ?? _liste?.diyetPlaniId ?? widget.planId;
      final secilen = planlar.any((p) => p.diyetPlaniId == istenen)
          ? istenen
          : (planlar.isEmpty ? null : planlar.first.diyetPlaniId);
      if (secilen == null) {
        if (!mounted) return;
        setState(() {
          _planlar = planlar;
          _liste = null;
          _hal = EkranHali.hazir;
        });
        return;
      }

      // Plan değiştiyse hafta seçimi sıfırlanır.
      final hafta = secilen == _liste?.diyetPlaniId ? _hafta : null;
      final liste = await _listeGetir(secilen, hafta);
      final alinanlar = await _isaretler.oku(isaretAnahtari(secilen, hafta));
      if (!mounted) return;
      setState(() {
        _planlar = planlar;
        _liste = liste;
        _hafta = hafta;
        _alinanlar = alinanlar;
        _hal = EkranHali.hazir;
        _mesgul = false;
      });
    } on ApiHatasi catch (hata) {
      if (hata.oturumYok) {
        if (mounted) girisEkraninaDon(context);
        return;
      }
      _hataGoster(hata.mesaj);
    } catch (_) {
      _hataGoster('Beklenmeyen bir hata oluştu. Tekrar dene.');
    }
  }

  void _hataGoster(String mesaj) {
    if (!mounted) return;
    if (_hal == EkranHali.hazir) {
      setState(() => _mesgul = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mesaj), behavior: SnackBarBehavior.floating));
      return;
    }
    setState(() {
      _hal = EkranHali.hata;
      _hataMesaji = mesaj;
    });
  }

  Future<void> _haftaSec(int? hafta) async {
    final liste = _liste;
    if (liste == null || hafta == _hafta) return;
    setState(() => _mesgul = true);
    try {
      final yeni = await _listeGetir(liste.diyetPlaniId, hafta);
      final alinanlar = await _isaretler.oku(isaretAnahtari(liste.diyetPlaniId, hafta));
      if (!mounted) return;
      setState(() {
        _liste = yeni;
        _hafta = hafta;
        _alinanlar = alinanlar;
        _mesgul = false;
      });
    } on ApiHatasi catch (hata) {
      _hataGoster(hata.mesaj);
    } catch (_) {
      _hataGoster('Beklenmeyen bir hata oluştu. Tekrar dene.');
    }
  }

  Future<void> _isaretle(int besinId, bool alindi) async {
    final liste = _liste;
    if (liste == null) return;
    final yeni = {..._alinanlar};
    if (alindi) {
      yeni.add(besinId);
    } else {
      yeni.remove(besinId);
    }
    setState(() => _alinanlar = yeni);
    await _isaretler.yaz(isaretAnahtari(liste.diyetPlaniId, _hafta), yeni);
  }

  Future<void> _isaretleriTemizle() async {
    final liste = _liste;
    if (liste == null) return;
    setState(() => _alinanlar = {});
    await _isaretler.yaz(isaretAnahtari(liste.diyetPlaniId, _hafta), {});
  }

  Future<void> _planSec() async {
    final simdiki = _liste?.diyetPlaniId;
    final secilen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final plan in _planlar)
              ListTile(
                leading: Icon(plan.diyetPlaniId == simdiki ? Icons.check_circle : Icons.calendar_month_outlined),
                title: Text(plan.listeBaslik),
                subtitle: Text('${plan.gunSayisi} gün · ${kisaTarih(plan.baslangicTarihi)}'),
                onTap: () => Navigator.pop(context, plan.diyetPlaniId),
              ),
          ],
        ),
      ),
    );
    if (secilen == null || secilen == simdiki || !mounted) return;
    widget.planSecildi?.call(secilen);
    setState(() => _mesgul = true);
    await _yukle(planId: secilen);
  }

  @override
  Widget build(BuildContext context) {
    final liste = _liste;
    return Stack(
      children: [
        switch (_hal) {
          EkranHali.yukleniyor => const Center(child: CircularProgressIndicator()),
          EkranHali.hata => _Bilgi(
              ikon: Icons.cloud_off,
              metin: _hataMesaji,
              dugme: 'Tekrar dene',
              basildi: () {
                setState(() => _hal = EkranHali.yukleniyor);
                _yukle();
              },
            ),
          EkranHali.hazir when liste == null => RefreshIndicator(
              onRefresh: _yukle,
              child: const _Bilgi(
                ikon: Icons.shopping_cart_outlined,
                metin: 'Alışveriş listen planından çıkar. Önce Planım sekmesinden bir plan oluştur.',
              ),
            ),
          EkranHali.hazir => RefreshIndicator(onRefresh: _yukle, child: _listeGorunumu(context, liste!)),
        },
        if (_mesgul)
          const Positioned.fill(
            child: ColoredBox(color: Colors.black12, child: Center(child: CircularProgressIndicator())),
          ),
      ],
    );
  }

  Widget _listeGorunumu(BuildContext context, AlisverisListesi liste) {
    final renkler = Theme.of(context).colorScheme;
    final yazilar = Theme.of(context).textTheme;
    final toplam = liste.kalemler.length;
    final alinan = liste.kalemler.where((k) => _alinanlar.contains(k.besinId)).length;
    final haftalar = haftaSayisi(liste.gunSayisi);
    final aralik = liste.ilkGun == liste.sonGun ? '${liste.ilkGun}. gün' : '${liste.ilkGun}-${liste.sonGun}. günler';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('${liste.listeBaslik} · ${liste.gunSayisi} gün', style: yazilar.titleMedium),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Alışveriş işlemleri',
                      onSelected: (secim) => switch (secim) {
                        'sec' => _planSec(),
                        _ => _isaretleriTemizle(),
                      },
                      itemBuilder: (context) => [
                        if (_planlar.length > 1) const PopupMenuItem(value: 'sec', child: Text('Başka planın listesi')),
                        const PopupMenuItem(value: 'temizle', child: Text('İşaretleri kaldır')),
                      ],
                    ),
                  ],
                ),
                Text(
                  '$aralik · ${kisaTarih(liste.ilkTarih)} – ${kisaTarih(liste.sonTarih)}',
                  style: TextStyle(color: renkler.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tahmini tutar ${paraYaz(liste.toplamTutar)}', style: yazilar.bodyLarge),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: toplam == 0 ? 0 : alinan / toplam,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 8),
                      Text('$alinan / $toplam alındı', style: TextStyle(color: renkler.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (haftalar > 1) ...[
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: const Text('Bütün plan'),
                    selected: _hafta == null,
                    onSelected: (_) => _haftaSec(null),
                  ),
                ),
                for (var hafta = 1; hafta <= haftalar; hafta++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('$hafta. hafta'),
                      selected: _hafta == hafta,
                      onSelected: (_) => _haftaSec(hafta),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (liste.kalemler.isEmpty) ...[
          const SizedBox(height: 24),
          const Text('Bu günlerde alınacak besin yok.', textAlign: TextAlign.center),
        ],
        for (final grup in liste.gruplar) ...[
          const SizedBox(height: 16),
          Text(grup.key, style: yazilar.labelLarge?.copyWith(color: renkler.primary)),
          const SizedBox(height: 4),
          for (final kalem in grup.value)
            _AlisverisSatiri(
              kalem: kalem,
              alindi: _alinanlar.contains(kalem.besinId),
              degisti: (alindi) => _isaretle(kalem.besinId, alindi),
            ),
        ],
        const SizedBox(height: 16),
        Text(
          'Miktarlar planındaki yenilebilir kısmın toplamıdır, markette alınabilecek şekilde yukarı yuvarlandı; '
          'kabuk, kemik ya da kılçık için biraz fazlası gerekebilir. Tutar market fiyatlarının ortancasına göre '
          'tahmindir.${liste.fiyatsizVar ? ' Fiyatı bilinmeyen besinler tutara katılmadı.' : ''}',
          style: yazilar.bodySmall?.copyWith(color: renkler.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _AlisverisSatiri extends StatelessWidget {
  const _AlisverisSatiri({required this.kalem, required this.alindi, required this.degisti});

  final AlisverisKalemi kalem;
  final bool alindi;
  final ValueChanged<bool> degisti;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    final tutar = kalem.tutar;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: CheckboxListTile(
        value: alindi,
        onChanged: (deger) => degisti(deger ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(
          kalem.besinAd,
          style: alindi
              ? TextStyle(decoration: TextDecoration.lineThrough, color: renkler.onSurfaceVariant)
              : null,
        ),
        subtitle: Text(kalem.miktarMetni),
        secondary: Text(
          tutar == null ? 'fiyat yok' : paraYaz(tutar),
          style: tutar == null || alindi ? TextStyle(color: renkler.onSurfaceVariant) : null,
        ),
      ),
    );
  }
}

/// Ortada ikon, metin ve isteğe bağlı düğme: boş liste ya da yükleme hatası. Aşağı çekip yenilenebilsin diye kaydırılır.
class _Bilgi extends StatelessWidget {
  const _Bilgi({required this.ikon, required this.metin, this.dugme, this.basildi});

  final IconData ikon;
  final String metin;
  final String? dugme;
  final VoidCallback? basildi;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    final dugmeMetni = dugme;
    return ListView(
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 48),
        Icon(ikon, size: 64, color: renkler.primary),
        const SizedBox(height: 16),
        Text(metin, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        if (dugmeMetni != null) ...[
          const SizedBox(height: 24),
          FilledButton(style: anaButonStili, onPressed: basildi, child: Text(dugmeMetni)),
        ],
      ],
    );
  }
}
