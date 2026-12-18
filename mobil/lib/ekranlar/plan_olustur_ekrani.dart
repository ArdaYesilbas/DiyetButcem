import 'package:diyetbutcem/bilesenler/hata_kutusu.dart';
import 'package:diyetbutcem/modeller/liste.dart';
import 'package:diyetbutcem/modeller/plan.dart';
import 'package:diyetbutcem/modeller/profil.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/liste_servisi.dart';
import 'package:diyetbutcem/servisler/plan_servisi.dart';
import 'package:diyetbutcem/servisler/profil_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/bicim.dart';
import 'package:diyetbutcem/yardimcilar/ekran_hali.dart';
import 'package:diyetbutcem/yardimcilar/para.dart';
import 'package:flutter/material.dart';

/// Yeni plan: liste, süre (1 hafta / 1 ay) ve başlangıç günü seçilir. Plan bütçeye göre sunucuda hazırlanır;
/// oluşturulan planla kapanır (Navigator.pop).
class PlanOlusturEkrani extends StatefulWidget {
  const PlanOlusturEkrani({super.key});

  @override
  State<PlanOlusturEkrani> createState() => _PlanOlusturEkraniState();
}

class _PlanOlusturEkraniState extends State<PlanOlusturEkrani> {
  // Bu ekranda basılan "Oluştur" için tek anahtar: bağlantı koparken tekrar basılırsa ikinci plan açılmaz.
  final String _istekAnahtari = PlanServisi.yeniIstekAnahtari();

  EkranHali _hal = EkranHali.yukleniyor;
  String _yuklemeHatasi = '';
  List<DiyetListesiOzet> _listeler = const [];
  Profil? _profil;

  int? _listeId;
  int _gunSayisi = 7;
  DateTime _baslangic = DateUtils.dateOnly(DateTime.now());

  bool _olusturuluyor = false;
  String? _hataMesaji;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final sonuclar = await Future.wait([ListeServisi().listele(), ProfilServisi().getir()]);
      if (!mounted) return;
      final listeler = sonuclar[0] as List<DiyetListesiOzet>;
      setState(() {
        _listeler = listeler;
        _profil = sonuclar[1] as Profil;
        _listeId = listeler.isEmpty ? null : listeler.first.diyetListesiId;
        _gunSayisi = (_profil?.aylik ?? false) ? 30 : 7;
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

  /// Planın bütçesi: profildeki dönem bütçesi planın gün sayısına çevrilir (sunucu da böyle hesaplar).
  double? get _planButcesi {
    final profil = _profil;
    final butce = profil?.butce;
    if (profil == null || butce == null) return null;
    return butce * _gunSayisi / (profil.aylik ? 30 : 7);
  }

  Future<void> _tarihSec() async {
    final bugun = DateUtils.dateOnly(DateTime.now());
    final secilen = await showDatePicker(
      context: context,
      initialDate: _baslangic,
      firstDate: bugun.subtract(const Duration(days: 30)),
      lastDate: bugun.add(const Duration(days: 90)),
      helpText: 'Plan hangi gün başlasın?',
    );
    if (secilen != null && mounted) setState(() => _baslangic = secilen);
  }

  Future<void> _olustur() async {
    final listeId = _listeId;
    if (listeId == null || _olusturuluyor) return;
    setState(() {
      _olusturuluyor = true;
      _hataMesaji = null;
    });

    try {
      final plan = await PlanServisi().olustur(
        diyetListesiId: listeId,
        gunSayisi: _gunSayisi,
        baslangic: _baslangic,
        istekAnahtari: _istekAnahtari,
      );
      if (!mounted) return;
      Navigator.pop(context, plan);
    } on ApiHatasi catch (hata) {
      _hataGoster(hata.mesaj);
    } catch (_) {
      _hataGoster('Beklenmeyen bir hata oluştu. Tekrar dene.');
    }
  }

  void _hataGoster(String mesaj) {
    if (!mounted) return;
    setState(() {
      _olusturuluyor = false;
      _hataMesaji = mesaj;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Yeni plan')),
      body: SafeArea(
        child: switch (_hal) {
          EkranHali.yukleniyor => const Center(child: CircularProgressIndicator()),
          EkranHali.hata => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_yuklemeHatasi, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: anaButonStili,
                      onPressed: () {
                        setState(() => _hal = EkranHali.yukleniyor);
                        _yukle();
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tekrar dene'),
                    ),
                  ],
                ),
              ),
            ),
          EkranHali.hazir => _icerik(context),
        },
      ),
    );
  }

  Widget _icerik(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    final yazilar = Theme.of(context).textTheme;
    final planButcesi = _planButcesi;
    final profil = _profil!;

    if (_listeler.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Plan için önce Listelerim sekmesinden diyet listeni ekle.',
            textAlign: TextAlign.center,
            style: yazilar.titleMedium,
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Hangi liste?', style: yazilar.titleMedium),
        const SizedBox(height: 8),
        for (final liste in _listeler)
          Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              leading: Icon(
                liste.diyetListesiId == _listeId ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: renkler.primary,
              ),
              title: Text(liste.baslik),
              subtitle: Text(
                liste.eslesmeyenSayisi > 0
                    ? '${liste.kalemSayisi} besin · ${liste.eslesmeyenSayisi} tanesi eksik, plana alınmaz'
                    : '${liste.kalemSayisi} besin',
              ),
              selected: liste.diyetListesiId == _listeId,
              onTap: _olusturuluyor ? null : () => setState(() => _listeId = liste.diyetListesiId),
            ),
          ),
        const SizedBox(height: 16),
        Text('Ne kadar süre?', style: yazilar.titleMedium),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 7, label: Text('1 hafta')),
            ButtonSegment(value: 30, label: Text('1 ay')),
          ],
          selected: {_gunSayisi},
          onSelectionChanged: _olusturuluyor ? null : (secim) => setState(() => _gunSayisi = secim.first),
        ),
        const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.event),
            title: const Text('Başlangıç'),
            subtitle: Text(gunluTarih(_baslangic)),
            trailing: const Icon(Icons.edit_calendar_outlined),
            onTap: _olusturuluyor ? null : _tarihSec,
          ),
        ),
        const SizedBox(height: 16),
        if (planButcesi == null)
          const HataKutusu(mesaj: 'Plan için önce Profil sekmesinden bütçeni gir.')
        else
          Text(
            'Bütçen ${paraYaz(profil.butce!)} / ${profil.aylik ? 'ay' : 'hafta'}. Bu plan için '
            '${paraYaz(planButcesi)}. Plan bütçeyi aşarsa pahalı besinler aynı türden (balık yerine balık), '
            'kalorisi ve proteini yakın daha ucuz besinlerle değişir; zeytinyağı ve salata sebzeleri değişmez, '
            'miktarlar azaltılmaz.',
            style: TextStyle(color: renkler.onSurfaceVariant),
          ),
        if (_hataMesaji != null) ...[
          const SizedBox(height: 16),
          HataKutusu(mesaj: _hataMesaji!),
        ],
        const SizedBox(height: 24),
        FilledButton(
          style: anaButonStili,
          onPressed: (_olusturuluyor || planButcesi == null || _listeId == null) ? null : _olustur,
          child: _olusturuluyor
              ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
              : const Text('Planı oluştur'),
        ),
      ],
    );
  }
}

/// Oluşturulan planın uyarılarını gösterir (plan sekmesi kullanır).
Future<void> planUyarilariniGoster(BuildContext context, Plan plan) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Planın hazır'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final uyari in plan.uyarilar)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.info_outline, size: 18)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(uyari)),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Tamam'))],
    ),
  );
}
