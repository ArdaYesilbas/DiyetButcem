import 'package:diyetbutcem/bilesenler/veri_kaynaklari.dart';
import 'package:diyetbutcem/ekranlar/alerjen_ekrani.dart';
import 'package:diyetbutcem/ekranlar/profil_duzenle_ekrani.dart';
import 'package:diyetbutcem/ekranlar/sevmediklerim_ekrani.dart';
import 'package:diyetbutcem/ekranlar/yonlendirme.dart';
import 'package:diyetbutcem/modeller/kullanici.dart';
import 'package:diyetbutcem/modeller/profil.dart';
import 'package:diyetbutcem/sabitler.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/kimlik_servisi.dart';
import 'package:diyetbutcem/servisler/profil_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/adres_ac.dart';
import 'package:diyetbutcem/yardimcilar/ekran_hali.dart';
import 'package:diyetbutcem/yardimcilar/para.dart';
import 'package:flutter/material.dart';

/// Ana ekrandaki Profil sekmesi: hesap bilgileri, bütçe ve dönem, alerjiler, sevmediği besinler, gizlilik
/// politikası, çıkış ve hesap silme. Bilgiler her açılışta sunucudan okunur; aşağı çekince yenilenir.
class ProfilSekmesi extends StatefulWidget {
  const ProfilSekmesi({
    super.key,
    required this.kullanici,
    required this.adSoyadDegisti,
    this.profilGetir,
    this.hesabiSil,
  });

  final Kullanici kullanici;

  /// Ad soyad değişince ana ekran da güncel adı göstersin diye.
  final ValueChanged<String> adSoyadDegisti;

  /// Profili getirir; boşsa sunucudan. Testlerde sahte veri vermek için.
  final Future<Profil> Function()? profilGetir;

  /// Hesabı siler; boşsa sunucuda siler. Testlerde sahte işlem vermek için.
  final Future<void> Function()? hesabiSil;

  @override
  State<ProfilSekmesi> createState() => _ProfilSekmesiState();
}

class _ProfilSekmesiState extends State<ProfilSekmesi> {
  final _servis = ProfilServisi();

  EkranHali _hal = EkranHali.yukleniyor;
  Profil? _profil;
  String _hataMesaji = '';
  bool _cikisYapiliyor = false;
  bool _siliniyor = false;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final profil = await (widget.profilGetir ?? _servis.getir)();
      if (!mounted) return;
      setState(() {
        _profil = profil;
        _hal = EkranHali.hazir;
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
    if (_profil != null) {
      // Aşağı çekip yenilerken hata olduysa eldeki bilgiler ekranda kalır.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mesaj), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    setState(() {
      _hal = EkranHali.hata;
      _hataMesaji = mesaj;
    });
  }

  void _tekrarDene() {
    setState(() => _hal = EkranHali.yukleniyor);
    _yukle();
  }

  Future<void> _duzenle() async {
    final profil = _profil;
    if (profil == null) return;
    final yeni = await Navigator.push<Profil>(
      context,
      MaterialPageRoute(builder: (_) => ProfilDuzenleEkrani(profil: profil)),
    );
    _guncellendi(yeni, 'Bilgilerin kaydedildi.');
  }

  Future<void> _alerjileriDuzenle() async {
    final profil = _profil;
    if (profil == null) return;
    final yeni = await Navigator.push<Profil>(
      context,
      MaterialPageRoute(builder: (_) => AlerjenEkrani(profil: profil)),
    );
    _guncellendi(yeni, 'Alerji bilgilerin kaydedildi.');
  }

  Future<void> _sevmedikleriDuzenle() async {
    final profil = _profil;
    if (profil == null) return;
    final yeni = await Navigator.push<Profil>(
      context,
      MaterialPageRoute(builder: (_) => SevmediklerimEkrani(profil: profil)),
    );
    _guncellendi(yeni, 'Sevmediğin besinler kaydedildi.');
  }

  /// Düzenleme ekranı kaydedip döndüyse yeni bilgileri gösterir; vazgeçildiyse (null) bir şey yapmaz.
  void _guncellendi(Profil? yeni, String mesaj) {
    if (yeni == null || !mounted) return;
    setState(() => _profil = yeni);
    widget.adSoyadDegisti(yeni.adSoyad);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mesaj), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _cikisYap() async {
    setState(() => _cikisYapiliyor = true);
    await KimlikServisi().cikisYap();
    if (!mounted) return;
    girisEkraninaDon(context);
  }

  /// Onaydan sonra hesabı ve bütün verileri siler, giriş ekranına döner. Google Play kuralı: hesap uygulamanın
  /// içinden silinebilmeli.
  Future<void> _hesabiSil() async {
    final eminMi = await showDialog<bool>(
      context: context,
      builder: (_) => const _HesapSilmeOnayi(),
    );
    if (eminMi != true || !mounted) return;

    setState(() => _siliniyor = true);
    try {
      await (widget.hesabiSil ?? KimlikServisi().hesabiSil)();
      if (!mounted) return;
      girisEkraninaDon(context, mesaj: 'Hesabın ve bütün verilerin silindi.');
    } on ApiHatasi catch (hata) {
      if (!mounted) return;
      if (hata.oturumYok) {
        // Hesap zaten silinmiş ya da oturum bitmiş: telefondaki oturum silindi.
        girisEkraninaDon(context);
        return;
      }
      setState(() => _siliniyor = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(hata.mesaj), behavior: SnackBarBehavior.floating),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _siliniyor = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hesap silinemedi. Bağlantını kontrol edip tekrar dene.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profil = _profil;
    if (_hal == EkranHali.yukleniyor || (_hal == EkranHali.hazir && profil == null)) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_hal == EkranHali.hata || profil == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_hataMesaji, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: anaButonStili,
                onPressed: _tekrarDene,
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar dene'),
              ),
            ],
          ),
        ),
      );
    }

    final butce = profil.butce;
    final butceMetni = butce == null
        ? 'Henüz girmedin. Planların bütçene göre hazırlanacak.'
        : '${profil.aylik ? 'Aylık' : 'Haftalık'} ${paraYaz(butce)}';
    final alerjiMetni = profil.alerjenler.isEmpty
        ? 'Alerji belirtmedin.'
        : profil.alerjenler.map((a) => a.ad).join(', ');
    final sevmedikMetni = profil.sevmedikler.isEmpty
        ? 'Seçmedin. Seçtiğin besinler planına girmez.'
        : profil.sevmedikler.map((b) => b.kesin ? '${b.ad} (kesin)' : b.ad).join(', ');

    return RefreshIndicator(
      onRefresh: _yukle,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _Baslik('Hesap'),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Ad soyad'),
            subtitle: Text(profil.adSoyad),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _duzenle,
          ),
          ListTile(
            leading: const Icon(Icons.mail_outline),
            title: const Text('E-posta'),
            subtitle: Text(profil.email),
          ),
          ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: const Text('Hesap türü'),
            subtitle: Text(widget.kullanici.adminMi ? 'Yönetici' : 'Üye'),
          ),
          const Divider(height: 32),
          const _Baslik('Bütçe'),
          ListTile(
            leading: const Icon(Icons.savings_outlined),
            title: const Text('Bütçe ve dönem'),
            subtitle: Text(butceMetni),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _duzenle,
          ),
          const Divider(height: 32),
          const _Baslik('Yemek tercihleri'),
          ListTile(
            leading: const Icon(Icons.health_and_safety_outlined),
            title: const Text('Alerjiler'),
            subtitle: Text(alerjiMetni),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _alerjileriDuzenle,
          ),
          ListTile(
            leading: const Icon(Icons.thumb_down_alt_outlined),
            title: const Text('Sevmediğin besinler'),
            subtitle: Text(sevmedikMetni, maxLines: 3, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _sevmedikleriDuzenle,
          ),
          const Divider(height: 32),
          const _Baslik('Hakkında'),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Veri kaynakları'),
            subtitle: const Text('Besin değerleri ve fiyatlar nereden geliyor?'),
            onTap: () => veriKaynaklariniGoster(context),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Gizlilik politikası'),
            subtitle: const Text('Hangi verilerin nasıl kullanıldığı ve silindiği'),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => adresAc(context, gizlilikAdresi),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: (_cikisYapiliyor || _siliniyor) ? null : _cikisYap,
            icon: const Icon(Icons.logout),
            label: Text(_cikisYapiliyor ? 'Çıkış yapılıyor...' : 'Çıkış yap'),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: (_cikisYapiliyor || _siliniyor) ? null : _hesabiSil,
            icon: const Icon(Icons.delete_forever_outlined),
            label: Text(_siliniyor ? 'Hesabın siliniyor...' : 'Hesabımı sil'),
          ),
        ],
      ),
    );
  }
}

/// Hesap silme onayı: ne silineceği yazar; kutu işaretlenmeden "Hesabımı sil" basılamaz. Onaylanırsa true döner.
class _HesapSilmeOnayi extends StatefulWidget {
  const _HesapSilmeOnayi();

  @override
  State<_HesapSilmeOnayi> createState() => _HesapSilmeOnayiState();
}

class _HesapSilmeOnayiState extends State<_HesapSilmeOnayi> {
  bool _anladim = false;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: renkler.error),
      title: const Text('Hesabın silinsin mi?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hesabın, diyet listelerin, planların, bütçen, alerjilerin ve besin tercihlerin kalıcı olarak '
              'silinir. Bu işlem geri alınamaz.',
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: _anladim,
              onChanged: (deger) => setState(() => _anladim = deger ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Anladım, hepsi silinsin'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: renkler.error, foregroundColor: renkler.onError),
          onPressed: _anladim ? () => Navigator.pop(context, true) : null,
          child: const Text('Hesabımı sil'),
        ),
      ],
    );
  }
}

/// Profildeki bölüm başlığı.
class _Baslik extends StatelessWidget {
  const _Baslik(this.metin);

  final String metin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Text(
        metin,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }
}
