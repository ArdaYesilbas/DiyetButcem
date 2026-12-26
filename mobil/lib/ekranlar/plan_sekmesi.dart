import 'package:diyetbutcem/ekranlar/kalem_degistir_sayfasi.dart';
import 'package:diyetbutcem/ekranlar/plan_olustur_ekrani.dart';
import 'package:diyetbutcem/ekranlar/yonlendirme.dart';
import 'package:diyetbutcem/modeller/kullanici.dart';
import 'package:diyetbutcem/modeller/liste.dart';
import 'package:diyetbutcem/modeller/plan.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/plan_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/bicim.dart';
import 'package:diyetbutcem/yardimcilar/ekran_hali.dart';
import 'package:diyetbutcem/yardimcilar/para.dart';
import 'package:flutter/material.dart';

/// Ana ekrandaki Planım sekmesi: en son planın günleri, öğünleri, değişen besinler ve tahmini maliyet.
/// Bir besine dokununca yerine konabilecek besinler açılır (kalem_degistir_sayfasi.dart).
class PlanSekmesi extends StatefulWidget {
  const PlanSekmesi({super.key, required this.kullanici, this.secilenPlanId, this.planSecildi});

  final Kullanici kullanici;

  /// Sekmeye dönülünce gösterilecek plan (en son açılan); boşsa en yeni plan.
  final int? secilenPlanId;

  /// Gösterilen plan değişince: Alışveriş sekmesi de aynı planı açsın diye.
  final ValueChanged<int>? planSecildi;

  @override
  State<PlanSekmesi> createState() => _PlanSekmesiState();
}

class _PlanSekmesiState extends State<PlanSekmesi> {
  final _servis = PlanServisi();

  EkranHali _hal = EkranHali.yukleniyor;
  String _hataMesaji = '';
  List<PlanOzet> _planlar = const [];
  Plan? _plan;
  int _gun = 1;
  bool _mesgul = false;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  /// Planları ve gösterilen planı (yoksa en yenisini) yükler.
  Future<void> _yukle({int? planId}) async {
    try {
      final planlar = await _servis.listele();
      final gosterilecek = planId ?? _plan?.id ?? widget.secilenPlanId;
      final secilen = planlar.any((p) => p.diyetPlaniId == gosterilecek)
          ? gosterilecek
          : (planlar.isEmpty ? null : planlar.first.diyetPlaniId);
      final plan = secilen == null ? null : await _servis.getir(secilen);
      if (!mounted) return;
      setState(() {
        _planlar = planlar;
        if (plan?.id != _plan?.id) _gun = plan == null ? 1 : _bugununGunu(plan);
        _plan = plan;
        _hal = EkranHali.hazir;
      });
      _bildir();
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
      _mesajGoster(mesaj);
      return;
    }
    setState(() {
      _hal = EkranHali.hata;
      _hataMesaji = mesaj;
    });
  }

  void _mesajGoster(String mesaj) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mesaj), behavior: SnackBarBehavior.floating));
  }

  /// Gösterilen planı ana ekrana bildirir.
  void _bildir() {
    final id = _plan?.id;
    if (id != null) widget.planSecildi?.call(id);
  }

  /// Besine dokununca: yerine konabilecek besinler alt sayfada açılır; biri seçilirse plan güncellenir.
  Future<void> _kalemiDegistir(PlanKalemi kalem) async {
    final plan = _plan;
    if (plan == null) return;
    final sonuc = await showModalBottomSheet<KalemDegisimSonucu>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => KalemDegistirSayfasi(planId: plan.id, kalem: kalem),
    );
    if (sonuc == null || !mounted) return;
    setState(() => _plan = sonuc.plan);
    final gunler = sonuc.gunSayisi > 1 ? '${sonuc.gunSayisi} günde' : '${kalem.gunNo}. günde';
    final sevmedik = sonuc.sevmediklereEklendi ? '${kalem.besinAd} sevmediklerine eklendi; ' : '';
    final yerine = sonuc.sevmediklereEklendi ? 'yerine' : '${kalem.besinAd} yerine';
    _mesajGoster('$sevmedik$yerine ${sonuc.yeniBesinAd} kondu ($gunler). '
        'Tahmini maliyet ${paraYaz(sonuc.plan.ozet.tahminiMaliyet)}.');
  }

  /// Plan bugün sürüyorsa bugünün gün numarası, sürmüyorsa 1.
  int _bugununGunu(Plan plan) {
    final fark = DateUtils.dateOnly(DateTime.now()).difference(plan.ozet.baslangicTarihi).inDays;
    return fark >= 0 && fark < plan.ozet.gunSayisi ? fark + 1 : 1;
  }

  Future<void> _yeniPlan() async {
    final plan = await Navigator.push<Plan>(
      context,
      MaterialPageRoute(builder: (_) => const PlanOlusturEkrani()),
    );
    if (plan == null || !mounted) return;
    setState(() {
      _plan = plan;
      _gun = _bugununGunu(plan);
      _planlar = [plan.ozet, ..._planlar.where((p) => p.diyetPlaniId != plan.id)];
      _hal = EkranHali.hazir;
    });
    _bildir();
    if (plan.uyarilar.isNotEmpty) await planUyarilariniGoster(context, plan);
  }

  Future<void> _planSec() async {
    final secilen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final plan in _planlar)
              ListTile(
                leading: Icon(plan.diyetPlaniId == _plan?.id ? Icons.check_circle : Icons.calendar_month_outlined),
                title: Text(plan.listeBaslik),
                subtitle: Text('${plan.gunSayisi} gün · ${_tarihAraligi(plan)}'),
                onTap: () => Navigator.pop(context, plan.diyetPlaniId),
              ),
          ],
        ),
      ),
    );
    if (secilen == null || secilen == _plan?.id || !mounted) return;
    setState(() => _mesgul = true);
    try {
      final plan = await _servis.getir(secilen);
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _gun = _bugununGunu(plan);
        _mesgul = false;
      });
      _bildir();
    } on ApiHatasi catch (hata) {
      _hataGoster(hata.mesaj);
    }
  }

  Future<void> _planiSil() async {
    final plan = _plan;
    if (plan == null) return;
    final eminMi = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Plan silinsin mi?'),
        content: Text('${plan.ozet.listeBaslik} · ${_tarihAraligi(plan.ozet)}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    if (eminMi != true || !mounted) return;

    setState(() => _mesgul = true);
    try {
      await _servis.sil(plan.id);
      if (!mounted) return;
      setState(() {
        _plan = null;
        _mesgul = false;
      });
      await _yukle();
    } on ApiHatasi catch (hata) {
      _hataGoster(hata.mesaj);
    }
  }

  static String _tarihAraligi(PlanOzet plan) {
    final son = DateUtils.addDaysToDate(plan.baslangicTarihi, plan.gunSayisi - 1);
    return '${kisaTarih(plan.baslangicTarihi)} – ${kisaTarih(son)}';
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    return Stack(
      children: [
        switch (_hal) {
          EkranHali.yukleniyor => const Center(child: CircularProgressIndicator()),
          EkranHali.hata => _BilgiEkrani(
              ikon: Icons.cloud_off,
              metin: _hataMesaji,
              dugme: 'Tekrar dene',
              basildi: () {
                setState(() => _hal = EkranHali.yukleniyor);
                _yukle();
              },
            ),
          EkranHali.hazir when plan == null => RefreshIndicator(
              onRefresh: _yukle,
              child: _BilgiEkrani(
                ikon: Icons.calendar_month,
                metin: 'Merhaba ${widget.kullanici.ad}! Listelerim sekmesinden diyet listeni ekle, sonra burada '
                    'bütçene göre haftalık ya da aylık planını oluştur.',
                dugme: 'Plan oluştur',
                basildi: _yeniPlan,
              ),
            ),
          EkranHali.hazir => RefreshIndicator(onRefresh: _yukle, child: _planGorunumu(context, plan!)),
        },
        if (_mesgul)
          const Positioned.fill(
            child: ColoredBox(color: Colors.black12, child: Center(child: CircularProgressIndicator())),
          ),
      ],
    );
  }

  Widget _planGorunumu(BuildContext context, Plan plan) {
    final renkler = Theme.of(context).colorScheme;
    final yazilar = Theme.of(context).textTheme;
    final ozet = plan.ozet;
    final asti = ozet.tahminiMaliyet > ozet.butce;
    final oran = ozet.butce <= 0 ? 0.0 : (ozet.tahminiMaliyet / ozet.butce).clamp(0.0, 1.0).toDouble();
    final fiyatsiz = plan.fiyatsizBesinler;
    final gunTarihi = DateUtils.addDaysToDate(ozet.baslangicTarihi, _gun - 1);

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
                      child: Text(
                        '${ozet.listeBaslik} · ${ozet.gunSayisi} gün',
                        style: yazilar.titleMedium,
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Plan işlemleri',
                      onSelected: (secim) => switch (secim) {
                        'yeni' => _yeniPlan(),
                        'sec' => _planSec(),
                        _ => _planiSil(),
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(value: 'yeni', child: Text('Yeni plan oluştur')),
                        if (_planlar.length > 1) const PopupMenuItem(value: 'sec', child: Text('Başka planı aç')),
                        const PopupMenuItem(value: 'sil', child: Text('Bu planı sil')),
                      ],
                    ),
                  ],
                ),
                Text(_tarihAraligi(ozet), style: TextStyle(color: renkler.onSurfaceVariant)),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tahmini maliyet ${paraYaz(ozet.tahminiMaliyet)} / bütçe ${paraYaz(ozet.butce)}',
                        style: yazilar.bodyLarge,
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: oran,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                        color: asti ? renkler.error : renkler.primary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        asti
                            ? 'Bütçeni ${paraYaz(ozet.tahminiMaliyet - ozet.butce)} aşıyor. Daha ucuz uygun besin '
                                'kalmadığı için bu kadarına inebildi.'
                            : '${paraYaz(ozet.butce - ozet.tahminiMaliyet)} bütçen kalıyor.',
                        style: TextStyle(color: asti ? renkler.error : renkler.onSurfaceVariant),
                      ),
                      if (fiyatsiz.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Fiyatı bilinmediği için maliyete katılmayanlar: ${fiyatsiz.join(', ')}.',
                          style: yazilar.bodySmall?.copyWith(color: renkler.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var gun = 1; gun <= ozet.gunSayisi; gun++)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text('$gun. gün'),
                    selected: gun == _gun,
                    onSelected: (_) => setState(() => _gun = gun),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: Text('$_gun. gün · ${gunluTarih(gunTarihi)}', style: yazilar.titleMedium)),
            Text(paraYaz(plan.gunMaliyeti(_gun)), style: yazilar.titleMedium),
          ],
        ),
        Text(
          'Bir besini değiştirmek için üstüne dokun.',
          style: yazilar.bodySmall?.copyWith(color: renkler.onSurfaceVariant),
        ),
        for (final ogun in plan.gununOgunleri(_gun)) ...[
          const SizedBox(height: 12),
          Text(ogunAdi(ogun.key), style: yazilar.labelLarge?.copyWith(color: renkler.primary)),
          const SizedBox(height: 4),
          for (final kalem in ogun.value) _PlanKalemiSatiri(kalem: kalem, basildi: () => _kalemiDegistir(kalem)),
        ],
      ],
    );
  }
}

class _PlanKalemiSatiri extends StatelessWidget {
  const _PlanKalemiSatiri({required this.kalem, required this.basildi});

  final PlanKalemi kalem;
  final VoidCallback basildi;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    final neden = kalem.degisimNedeni;
    final asil = kalem.asilBesinAd;
    final hamMetin = kalem.hamMetin;
    final alt = StringBuffer(gramYaz(kalem.gram));
    if (neden == null && hamMetin != null && hamMetin.isNotEmpty) alt.write(' · listede: $hamMetin');
    // Değişende listedeki asıl satır yazılır ("1 kase mercimek çorbası yerine"); yoksa listedeki besinin adı.
    final yerine = (hamMetin != null && hamMetin.isNotEmpty) ? hamMetin : asil;
    if (neden != null) alt.write('\n${degisimMetni(neden)}${yerine == null ? '' : ': $yerine yerine'}');

    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        leading: neden == null ? null : Icon(Icons.swap_horiz, color: renkler.tertiary),
        title: Text(kalem.besinAd),
        subtitle: Text(alt.toString()),
        isThreeLine: neden != null,
        trailing: Text(
          kalem.fiyatVar ? paraYaz(kalem.maliyet) : 'fiyat yok',
          style: kalem.fiyatVar ? null : TextStyle(color: renkler.onSurfaceVariant),
        ),
        onTap: basildi,
      ),
    );
  }
}

/// Ortada ikon, metin ve bir düğme: boş plan ya da yükleme hatası için. Aşağı çekip yenilenebilsin diye kaydırılır.
class _BilgiEkrani extends StatelessWidget {
  const _BilgiEkrani({required this.ikon, required this.metin, required this.dugme, required this.basildi});

  final IconData ikon;
  final String metin;
  final String dugme;
  final VoidCallback basildi;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 48),
        Icon(ikon, size: 64, color: renkler.primary),
        const SizedBox(height: 16),
        Text(metin, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 24),
        FilledButton(style: anaButonStili, onPressed: basildi, child: Text(dugme)),
      ],
    );
  }
}
