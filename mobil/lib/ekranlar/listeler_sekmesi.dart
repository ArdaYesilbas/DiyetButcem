import 'package:diyetbutcem/ekranlar/liste_duzenle_ekrani.dart';
import 'package:diyetbutcem/ekranlar/yonlendirme.dart';
import 'package:diyetbutcem/modeller/liste.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/liste_on_kontrolu.dart';
import 'package:diyetbutcem/servisler/liste_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/bicim.dart';
import 'package:diyetbutcem/yardimcilar/ekran_hali.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Ana ekrandaki Listelerim sekmesi: diyetisyenin verdiği listeler. Yeni liste fotoğraftan okunur ya da elle
/// girilir; listeye dokununca düzenleme ekranı açılır.
class ListelerSekmesi extends StatefulWidget {
  const ListelerSekmesi({super.key});

  @override
  State<ListelerSekmesi> createState() => _ListelerSekmesiState();
}

class _ListelerSekmesiState extends State<ListelerSekmesi> {
  final _servis = ListeServisi();

  EkranHali _hal = EkranHali.yukleniyor;
  List<DiyetListesiOzet> _listeler = const [];
  String _hataMesaji = '';
  bool _mesgul = false;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final listeler = await _servis.listele();
      if (!mounted) return;
      setState(() {
        _listeler = listeler;
        _hal = EkranHali.hazir;
      });
    } on ApiHatasi catch (hata) {
      if (hata.oturumYok) {
        if (mounted) girisEkraninaDon(context);
        return;
      }
      _yuklemeHatasi(hata.mesaj);
    } catch (_) {
      _yuklemeHatasi('Beklenmeyen bir hata oluştu. Tekrar dene.');
    }
  }

  void _yuklemeHatasi(String mesaj) {
    if (!mounted) return;
    if (_hal == EkranHali.hazir) {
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

  Future<void> _ekleSecenekleri() async {
    final secim = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Fotoğrafını çek'),
              subtitle: const Text('Kâğıttaki listeyi kamerayla oku'),
              onTap: () => Navigator.pop(context, 'kamera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeriden seç'),
              subtitle: const Text('Telefondaki bir fotoğraftan oku'),
              onTap: () => Navigator.pop(context, 'galeri'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_note),
              title: const Text('Elle gir'),
              subtitle: const Text('Besinleri tek tek ekle'),
              onTap: () => Navigator.pop(context, 'elle'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (secim) {
      case 'kamera':
        await _fotograftanOku(ImageSource.camera);
      case 'galeri':
        await _fotograftanOku(ImageSource.gallery);
      case 'elle':
        await _elleGir();
    }
  }

  Future<void> _elleGir() =>
      _duzenle(DiyetListesi(baslik: 'Liste ${kisaTarih(DateTime.now())}', kaynak: 'Elle', kalemler: const []));

  /// Okuma hatası, kapatılana kadar duran bir pencereyle gösterilir: okuma uzun sürebildiği için birkaç saniyelik bir
  /// alt yazı gözden kaçıyordu.
  Future<void> _okumaHatasiGoster(String mesaj) async {
    final elle = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Liste okunamadı'),
        content: Text(mesaj),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Elle gir')),
          FilledButton(onPressed: () => Navigator.pop(context, false), child: const Text('Tamam')),
        ],
      ),
    );
    if (elle == true && mounted) await _elleGir();
  }

  /// Fotoğraf Google'ın yapay zekâ hizmetine gideceği için her seferinde açık onay istenir.
  Future<bool> _onayIste() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Fotoğraf Google\'a gönderilecek'),
        content: const SingleChildScrollView(
          child: Text(
            'Listeni okumak için fotoğraf, Google\'ın Gemini yapay zekâ hizmetine gönderilir. Fotoğraftaki konum '
            've telefon bilgileri gönderilmeden silinir; fotoğraf bizde saklanmaz.\n\n'
            'Ücretsiz hizmette Google, gönderilen içeriği ürünlerini geliştirmek için kullanabilir ve çalışanları '
            'inceleyebilir. Fotoğrafta adın, telefon numaran gibi kişisel bilgiler görünmesin.\n\n'
            'Günde 10 liste okutabilirsin; fotoğraftan liste çıkmazsa hakkından düşülmez.\n\n'
            'Bu özellik 18 yaşından büyükler içindir. İstemezsen listeyi elle girebilirsin.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Onaylıyorum')),
        ],
      ),
    );
    return onay == true;
  }

  /// Telefondaki kontrol fotoğrafta liste göremezse sorulur. El yazısı listeleri telefon okuyamayabilir; o yüzden
  /// yine de gönderilebilir (liste çıkmazsa hak düşmez). Çok küçük fotoğraf gönderilemez: yapay zekâ da okuyamaz,
  /// tahminle yanlış besinler yazabilir.
  Future<bool> _yineDeGonderilsinMi(OnKontrol sonuc) async {
    final yineDe = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(switch (sonuc) {
          OnKontrol.cokKucuk => 'Fotoğraf çok küçük',
          OnKontrol.yaziYok => 'Fotoğrafta yazı göremedim',
          _ => 'Bu bir diyet listesine benzemiyor',
        }),
        content: Text(
          sonuc == OnKontrol.cokKucuk
              ? 'Bu fotoğraftaki yazılar okunamayacak kadar küçük. İnternetten aldıysan arama sonucundaki küçük resmi '
                  'değil, resmin büyük hâlini kaydet ya da listenin fotoğrafını telefonla çek.'
              : 'Listenin tamamı görünecek şekilde, aydınlık bir yerde net bir fotoğraf çekmeyi dene. Liste el '
                  'yazısıysa telefon okuyamamış olabilir; yine de gönderebilirsin. Fotoğraftan liste çıkmazsa '
                  'hakkından düşülmez.',
        ),
        actions: [
          if (sonuc == OnKontrol.cokKucuk)
            FilledButton(onPressed: () => Navigator.pop(context, false), child: const Text('Tamam'))
          else ...[
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Başka fotoğraf')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yine de gönder')),
          ],
        ],
      ),
    );
    return yineDe == true;
  }

  Future<void> _fotograftanOku(ImageSource kaynak) async {
    XFile? dosya;
    try {
      // Küçültülmüş JPEG: yükleme hızlı olsun, yazılar yine okunsun.
      dosya = await ImagePicker().pickImage(source: kaynak, maxWidth: 2000, maxHeight: 2000, imageQuality: 85);
    } catch (_) {
      if (mounted) _mesajGoster('Fotoğraf alınamadı. Kamera ya da galeri iznini kontrol et.');
      return;
    }
    if (dosya == null || !mounted) return;

    // Önce telefonda bakılır: liste değilse sunucuya hiç gitmez.
    setState(() => _mesgul = true);
    final onKontrol = await fotografiOnKontrolEt(dosya.path);
    if (!mounted) return;
    setState(() => _mesgul = false);
    if (onKontrol != OnKontrol.liste && !await _yineDeGonderilsinMi(onKontrol)) return;
    if (!mounted || !await _onayIste() || !mounted) return;

    setState(() => _mesgul = true);
    try {
      final bayt = await dosya.readAsBytes();
      final taslak = await _servis.fotograftanOku(bayt, onay: true);
      if (!mounted) return;
      setState(() => _mesgul = false);
      await _duzenle(
        taslak.liste,
        uyarilar: [
          ...taslak.uyarilar,
          if (taslak.kalanHak <= 3) 'Bugün ${taslak.kalanHak} fotoğraf okuma hakkın kaldı.',
          'Okunanları fotoğrafla karşılaştır; yanlış olanlara dokunup düzelt.',
        ],
      );
    } on ApiHatasi catch (hata) {
      if (!mounted) return;
      setState(() => _mesgul = false);
      await _okumaHatasiGoster(hata.mesaj);
    } catch (_) {
      if (!mounted) return;
      setState(() => _mesgul = false);
      await _okumaHatasiGoster('Fotoğraf okunamadı. Tekrar dene ya da listeyi elle gir.');
    }
  }

  Future<void> _ac(DiyetListesiOzet ozet) async {
    setState(() => _mesgul = true);
    try {
      final liste = await _servis.getir(ozet.diyetListesiId);
      if (!mounted) return;
      setState(() => _mesgul = false);
      await _duzenle(liste);
    } on ApiHatasi catch (hata) {
      if (!mounted) return;
      setState(() => _mesgul = false);
      _mesajGoster(hata.mesaj);
    }
  }

  Future<void> _duzenle(DiyetListesi liste, {List<String> uyarilar = const []}) async {
    final degisti = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ListeDuzenleEkrani(liste: liste, uyarilar: uyarilar)),
    );
    if (degisti == true && mounted) _yukle();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: _hal == EkranHali.hazir
          ? FloatingActionButton.extended(
              onPressed: _mesgul ? null : _ekleSecenekleri,
              icon: const Icon(Icons.add),
              label: const Text('Liste ekle'),
            )
          : null,
      body: Stack(
        children: [
          switch (_hal) {
            EkranHali.yukleniyor => const Center(child: CircularProgressIndicator()),
            EkranHali.hata => _HataEkrani(
                mesaj: _hataMesaji,
                tekrarDene: () {
                  setState(() => _hal = EkranHali.yukleniyor);
                  _yukle();
                },
              ),
            EkranHali.hazir => RefreshIndicator(onRefresh: _yukle, child: _icerik(context)),
          },
          if (_mesgul) const _OkunuyorKatmani(),
        ],
      ),
    );
  }

  Widget _icerik(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    if (_listeler.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(32),
        children: [
          Icon(Icons.receipt_long, size: 64, color: renkler.primary),
          const SizedBox(height: 16),
          Text(
            'Diyetisyeninin verdiği listeyi ekle.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Kâğıttaki listenin fotoğrafını çekersen uygulama besinleri ve miktarları okur; sen kontrol edip '
            'kaydedersin. İstersen besinleri elle de girebilirsin.',
            textAlign: TextAlign.center,
            style: TextStyle(color: renkler.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            style: anaButonStili,
            onPressed: _mesgul ? null : _ekleSecenekleri,
            icon: const Icon(Icons.add),
            label: const Text('Liste ekle'),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: _listeler.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final liste = _listeler[i];
        final eksik = liste.eslesmeyenSayisi > 0 ? ' · ${liste.eslesmeyenSayisi} tanesi eksik' : '';
        final tur = liste.diyetTuru == null ? '' : ' · ${liste.diyetTuru}';
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(liste.kaynak == 'Foto' ? Icons.photo_camera_outlined : Icons.edit_note),
            title: Text(liste.baslik),
            subtitle: Text('${liste.kalemSayisi} besin$tur · ${kisaTarih(liste.olusturmaTarihi.toLocal())}$eksik'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _mesgul ? null : () => _ac(liste),
          ),
        );
      },
    );
  }
}

/// Fotoğraf okunurken ya da liste açılırken ekranı kaplayan bekleme katmanı.
class _OkunuyorKatmani extends StatelessWidget {
  const _OkunuyorKatmani();

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    return Positioned.fill(
      child: ColoredBox(
        color: renkler.surface.withValues(alpha: 0.85),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text('Bekle...', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                'Fotoğraf okunuyorsa bu bir dakika kadar sürebilir.',
                style: TextStyle(color: renkler.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HataEkrani extends StatelessWidget {
  const _HataEkrani({required this.mesaj, required this.tekrarDene});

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
