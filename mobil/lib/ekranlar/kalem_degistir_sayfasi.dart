import 'package:diyetbutcem/modeller/plan.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/plan_servisi.dart';
import 'package:diyetbutcem/yardimcilar/bicim.dart';
import 'package:diyetbutcem/yardimcilar/para.dart';
import 'package:flutter/material.dart';

/// Elle değiştirmenin sonucu: planın yeni hâli, yerine konan besin ve kaç günde değiştiği.
class KalemDegisimSonucu {
  const KalemDegisimSonucu({required this.plan, required this.yeniBesinAd, required this.gunSayisi});

  final Plan plan;
  final String yeniBesinAd;
  final int gunSayisi;
}

/// Planım'da bir besine dokununca açılan alt sayfa: yerine konabilecek besinler (en uygunu önce), "bütün günlerde"
/// ve "sevmediklerime ekle" seçenekleri. Bir besin seçilince plan değişir ve sayfa [KalemDegisimSonucu] ile kapanır.
class KalemDegistirSayfasi extends StatefulWidget {
  const KalemDegistirSayfasi({
    super.key,
    required this.planId,
    required this.kalem,
    this.seceneklerGetir,
    this.degistir,
  });

  final int planId;
  final PlanKalemi kalem;

  /// Seçenekleri getirir ve değiştirir; boşsa sunucudan. Testlerde sahte işlem vermek için.
  final Future<KalemSecenekleri> Function()? seceneklerGetir;
  final Future<Plan> Function(int besinId, bool tumGunler, bool sevmediklereEkle)? degistir;

  @override
  State<KalemDegistirSayfasi> createState() => _KalemDegistirSayfasiState();
}

class _KalemDegistirSayfasiState extends State<KalemDegistirSayfasi> {
  final _servis = PlanServisi();

  KalemSecenekleri? _secenekler;
  String? _hata;
  bool _tumGunler = true;
  bool _sevmediklereEkle = false;

  /// Kaydedilen seçeneğin besini (o satırda bekleme göstergesi döner).
  int? _kaydedilen;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  void _tekrarDene() {
    setState(() => _hata = null);
    _yukle();
  }

  Future<void> _yukle() async {
    final getir = widget.seceneklerGetir ?? () => _servis.secenekler(widget.planId, widget.kalem.planKalemiId);
    try {
      final secenekler = await getir();
      if (!mounted) return;
      setState(() => _secenekler = secenekler);
    } on ApiHatasi catch (hata) {
      if (mounted) setState(() => _hata = hata.mesaj);
    } catch (_) {
      if (mounted) setState(() => _hata = 'Seçenekler yüklenemedi. Tekrar dene.');
    }
  }

  Future<void> _sec(KalemSecenegi secenek, KalemSecenekleri secenekler) async {
    if (_kaydedilen != null) return;
    setState(() {
      _kaydedilen = secenek.besinId;
      _hata = null;
    });
    final tumGunler = _tumGunler && secenekler.ayniKalemSayisi > 1;
    try {
      final degistir = widget.degistir ??
          (int id, bool hepsi, bool ekle) => _servis.kalemiDegistir(
                widget.planId,
                widget.kalem.planKalemiId,
                besinId: id,
                tumGunler: hepsi,
                sevmediklereEkle: ekle,
              );
      final plan = await degistir(secenek.besinId, tumGunler, _sevmediklereEkle);
      if (!mounted) return;
      Navigator.pop(
        context,
        KalemDegisimSonucu(
          plan: plan,
          yeniBesinAd: secenek.besinAd,
          gunSayisi: tumGunler ? secenekler.ayniKalemSayisi : 1,
        ),
      );
    } on ApiHatasi catch (hata) {
      if (mounted) {
        setState(() {
          _kaydedilen = null;
          _hata = hata.mesaj;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _kaydedilen = null;
          _hata = 'Değiştirilemedi. Tekrar dene.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    final yazilar = Theme.of(context).textTheme;
    final kalem = widget.kalem;
    final secenekler = _secenekler;
    final yukseklik = MediaQuery.sizeOf(context).height * 0.8;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: yukseklik),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${kalem.besinAd} yerine ne gelsin?', style: yazilar.titleLarge),
                const SizedBox(height: 4),
                Text(
                  '${gramYaz(kalem.gram)} · ${kalem.fiyatVar ? paraYaz(kalem.maliyet) : 'fiyat yok'}'
                  '${secenekler?.asilBesinAd == null ? '' : ' · listede: ${secenekler!.asilBesinAd}'}',
                  style: TextStyle(color: renkler.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (secenekler != null && secenekler.ayniKalemSayisi > 1)
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              value: _tumGunler,
              onChanged: _kaydedilen == null ? (deger) => setState(() => _tumGunler = deger) : null,
              title: const Text('Bütün günlerde değiştir'),
              subtitle: Text(_tumGunler
                  ? 'Plandaki ${secenekler.ayniKalemSayisi} günün hepsinde değişir.'
                  : 'Yalnızca ${kalem.gunNo}. günde değişir.'),
            ),
          if (secenekler != null)
            CheckboxListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              value: _sevmediklereEkle,
              onChanged: _kaydedilen == null ? (deger) => setState(() => _sevmediklereEkle = deger ?? false) : null,
              title: Text('${kalem.besinAd} sevmediklerime eklensin'),
              subtitle: const Text('Sonraki planlarında yerine başka besin gelir.'),
            ),
          if (_hata != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Row(
                children: [
                  Expanded(child: Text(_hata!, style: TextStyle(color: renkler.error))),
                  if (secenekler == null) TextButton(onPressed: _tekrarDene, child: const Text('Tekrar dene')),
                ],
              ),
            ),
          const Divider(height: 16),
          if (secenekler == null && _hata == null)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (secenekler != null && secenekler.secenekler.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Text(
                'Bu besinin yerine konabilecek uygun bir besin bulunamadı. Alerjilerin, kesin kaçındıkların ve '
                'sevmediğin besinler hesaba katıldı.',
              ),
            ),
          if (secenekler != null && secenekler.secenekler.isNotEmpty)
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  for (final secenek in secenekler.secenekler)
                    _SecenekSatiri(
                      secenek: secenek,
                      simdikiMaliyet: kalem.fiyatVar ? kalem.maliyet : null,
                      kaydediliyor: _kaydedilen == secenek.besinId,
                      basildi: _kaydedilen == null ? () => _sec(secenek, secenekler) : null,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SecenekSatiri extends StatelessWidget {
  const _SecenekSatiri({
    required this.secenek,
    required this.simdikiMaliyet,
    required this.kaydediliyor,
    required this.basildi,
  });

  final KalemSecenegi secenek;
  final double? simdikiMaliyet;
  final bool kaydediliyor;
  final VoidCallback? basildi;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    final maliyet = secenek.maliyet;
    final simdiki = simdikiMaliyet;
    final etiket = secenek.listedekiBesin
        ? ' · listedeki besin'
        : secenek.ayniTur
            ? ' · aynı türden'
            : '';
    String? fark;
    if (maliyet != null && simdiki != null) {
      final f = maliyet - simdiki;
      if (f.abs() >= 0.01) fark = '${f > 0 ? '+' : '−'}${paraYaz(f.abs())}';
    }

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: Icon(
        secenek.listedekiBesin ? Icons.undo : Icons.swap_horiz,
        color: secenek.listedekiBesin ? renkler.primary : renkler.tertiary,
      ),
      title: Text(secenek.besinAd),
      subtitle: Text('${gramYaz(secenek.gram)}$etiket'),
      trailing: kaydediliyor
          ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(maliyet == null ? 'fiyat yok' : paraYaz(maliyet)),
                if (fark != null)
                  Text(
                    fark,
                    style: TextStyle(
                      fontSize: 12,
                      color: fark.startsWith('+') ? renkler.error : renkler.primary,
                    ),
                  ),
              ],
            ),
      onTap: basildi,
    );
  }
}
