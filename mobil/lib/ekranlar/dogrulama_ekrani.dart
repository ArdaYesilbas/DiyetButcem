import 'package:diyetbutcem/bilesenler/bilgi_kutusu.dart';
import 'package:diyetbutcem/bilesenler/hata_kutusu.dart';
import 'package:diyetbutcem/ekranlar/yonlendirme.dart';
import 'package:diyetbutcem/modeller/kullanici.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/kimlik_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/bekleme_sayaci.dart';
import 'package:diyetbutcem/yardimcilar/dogrulayicilar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// E-posta doğrulama: kullanıcı e-postasına gelen 6 haneli kodu yazar.
///
/// Kayıttan hemen sonra kod zaten gönderilmiştir ([kodGonderildi] true). Girişte ya da uygulama yeniden
/// açıldığında kod kendiliğinden gönderilmez (e-posta kotası boşa gitmesin); kullanıcı "Kod gönder"e basar.
class DogrulamaEkrani extends StatefulWidget {
  const DogrulamaEkrani({super.key, required this.kullanici, this.kodGonderildi = false});

  final Kullanici kullanici;
  final bool kodGonderildi;

  @override
  State<DogrulamaEkrani> createState() => _DogrulamaEkraniState();
}

class _DogrulamaEkraniState extends State<DogrulamaEkrani> {
  /// API'deki tekrar gönderme aralığıyla aynı.
  static const int _tekrarGondermeSaniye = 60;

  final _formAnahtari = GlobalKey<FormState>();
  final _kod = TextEditingController();
  final _kimlik = KimlikServisi();

  late bool _kodGonderildi = widget.kodGonderildi;
  bool _dogrulaniyor = false;
  bool _gonderiliyor = false;
  bool _cikisYapiliyor = false;
  String? _hataMesaji;
  String? _bilgiMesaji;

  // "Kodu tekrar gönder" butonunun geri sayımı (60 sn ya da sunucunun söylediği süre).
  late final BeklemeSayaci _tekrarBekleme = BeklemeSayaci(() {
    if (mounted) setState(() {});
  });

  bool get _mesgul => _dogrulaniyor || _gonderiliyor || _cikisYapiliyor;

  @override
  void initState() {
    super.initState();
    if (widget.kodGonderildi) {
      // Sayaç her saniye setState çağırır; ilk kare çizildikten sonra başlatılır.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tekrarBekleme.baslat(_tekrarGondermeSaniye);
      });
    }
  }

  @override
  void dispose() {
    _tekrarBekleme.kapat();
    _kod.dispose();
    super.dispose();
  }

  Future<void> _dogrula() async {
    if (_mesgul) return;
    if (!_formAnahtari.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _dogrulaniyor = true;
      _hataMesaji = null;
      _bilgiMesaji = null;
    });

    try {
      final kullanici = await _kimlik.epostaDogrula(_kod.text.trim());
      if (!mounted) return;
      oturumEkraninaGec(
        context,
        kullanici,
        karsilamaMesaji: 'E-postan doğrulandı. Hoş geldin, ${kullanici.ad}!',
      );
    } on ApiHatasi catch (hata) {
      _hatayiIsle(hata);
    } catch (_) {
      _hataGoster('Beklenmeyen bir hata oluştu. Tekrar dene.');
    }
  }

  Future<void> _kodGonder() async {
    if (_mesgul || _tekrarBekleme.bekliyor) return;
    setState(() {
      _gonderiliyor = true;
      _hataMesaji = null;
      _bilgiMesaji = null;
    });

    try {
      await _kimlik.dogrulamaKoduGonder();
      if (!mounted) return;
      setState(() {
        _gonderiliyor = false;
        _kodGonderildi = true;
        _bilgiMesaji = 'Kodu ${widget.kullanici.email} adresine gönderdik.';
      });
      _tekrarBekleme.baslat(_tekrarGondermeSaniye);
    } on ApiHatasi catch (hata) {
      if (hata.durumKodu == 409) {
        // E-posta zaten doğrulanmış (ör. başka bir telefondan): güncel bilgiyle devam et.
        await _guncelKullaniciylaDevamEt();
        return;
      }
      final bekle = hata.bekleSaniye;
      if (bekle != null) _tekrarBekleme.baslat(bekle);
      _hatayiIsle(hata);
    } catch (_) {
      _hataGoster('Beklenmeyen bir hata oluştu. Tekrar dene.');
    }
  }

  Future<void> _guncelKullaniciylaDevamEt() async {
    try {
      final kullanici = await _kimlik.mevcutKullanici();
      if (!mounted) return;
      if (kullanici == null) {
        girisEkraninaDon(context);
      } else {
        oturumEkraninaGec(context, kullanici);
      }
    } on ApiHatasi catch (hata) {
      _hatayiIsle(hata);
    }
  }

  Future<void> _cikisYap() async {
    setState(() => _cikisYapiliyor = true);
    await _kimlik.cikisYap();
    if (!mounted) return;
    girisEkraninaDon(context);
  }

  void _hatayiIsle(ApiHatasi hata) {
    if (hata.oturumYok) {
      // Oturumun süresi dolmuş: kodu girse de işe yaramaz, önce tekrar giriş yapmalı.
      if (mounted) girisEkraninaDon(context);
      return;
    }
    _hataGoster(hata.mesaj);
  }

  void _hataGoster(String mesaj) {
    if (!mounted) return;
    setState(() {
      _dogrulaniyor = false;
      _gonderiliyor = false;
      _hataMesaji = mesaj;
    });
  }

  String get _gonderButonuMetni {
    final metin = _kodGonderildi ? 'Kodu tekrar gönder' : 'Kod gönder';
    return _tekrarBekleme.bekliyor ? '$metin (${sureYaz(_tekrarBekleme.kalanSaniye)})' : metin;
  }

  @override
  Widget build(BuildContext context) {
    final yazilar = Theme.of(context).textTheme;
    final email = widget.kullanici.email;
    final aciklama = _kodGonderildi
        ? '$email adresine 6 haneli bir kod gönderdik. Kod 15 dakika geçerli.'
        : 'Hesabını kullanmaya başlamadan önce e-posta adresini doğrulaman gerekiyor. '
            '$email adresine kod göndermek için "Kod gönder"e bas. Elinde daha önce gelen '
            'bir kod varsa doğrudan yazabilirsin.';

    return Scaffold(
      appBar: AppBar(
        title: const Text('E-postanı doğrula'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formAnahtari,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.mark_email_unread_outlined,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(aciklama, textAlign: TextAlign.center, style: yazilar.bodyLarge),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _kod,
                  decoration: alanGorunumu('Doğrulama kodu', Icons.pin_outlined),
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  style: yazilar.headlineSmall?.copyWith(letterSpacing: 8),
                  enabled: !_mesgul,
                  validator: kodDogrula,
                  onFieldSubmitted: (_) => _dogrula(),
                ),
                if (_hataMesaji != null) ...[
                  const SizedBox(height: 16),
                  HataKutusu(mesaj: _hataMesaji!),
                ],
                if (_bilgiMesaji != null) ...[
                  const SizedBox(height: 16),
                  BilgiKutusu(mesaj: _bilgiMesaji!),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  style: anaButonStili,
                  onPressed: _mesgul ? null : _dogrula,
                  child: _dogrulaniyor ? const _Yukleniyor() : const Text('Doğrula'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: (_mesgul || _tekrarBekleme.bekliyor) ? null : _kodGonder,
                  child: _gonderiliyor ? const _Yukleniyor() : Text(_gonderButonuMetni),
                ),
                const SizedBox(height: 16),
                Text(
                  'Kod gelmediyse gereksiz (spam) klasörüne de bak.',
                  textAlign: TextAlign.center,
                  style: yazilar.bodySmall,
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: _mesgul ? null : _cikisYap,
                  child: const Text('E-posta yanlış mı? Çıkış yap'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Yukleniyor extends StatelessWidget {
  const _Yukleniyor();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 22,
      child: CircularProgressIndicator(strokeWidth: 2.5),
    );
  }
}
