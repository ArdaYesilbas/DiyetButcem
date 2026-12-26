import 'package:diyetbutcem/bilesenler/google_dugmesi.dart';
import 'package:diyetbutcem/bilesenler/hata_kutusu.dart';
import 'package:diyetbutcem/ekranlar/kayit_ekrani.dart';
import 'package:diyetbutcem/ekranlar/sifremi_unuttum_ekrani.dart';
import 'package:diyetbutcem/ekranlar/yonlendirme.dart';
import 'package:diyetbutcem/sabitler.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/kimlik_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/adres_ac.dart';
import 'package:diyetbutcem/yardimcilar/bekleme_sayaci.dart';
import 'package:diyetbutcem/yardimcilar/dogrulayicilar.dart';
import 'package:diyetbutcem/yardimcilar/ekran_hali.dart';
import 'package:flutter/material.dart';

/// E-posta ve şifreyle ya da Google hesabıyla giriş ekranı.
class GirisEkrani extends StatefulWidget {
  const GirisEkrani({super.key, this.mesaj});

  /// Ekran açılınca altta gösterilecek bilgi (ör. "Hesabın silindi").
  final String? mesaj;

  @override
  State<GirisEkrani> createState() => _GirisEkraniState();
}

class _GirisEkraniState extends State<GirisEkrani> {
  final _formAnahtari = GlobalKey<FormState>();
  final _eposta = TextEditingController();
  final _sifre = TextEditingController();
  final _kimlik = KimlikServisi();

  EkranHali _hal = EkranHali.hazir;
  String _hataMesaji = '';
  bool _sifreGizli = true;

  // Çok fazla denemeden sonraki geri sayım. Bitince hata kutusu kalkar, buton yeniden açılır.
  late final BeklemeSayaci _bekleme = BeklemeSayaci(_beklemeDegisti);

  void _beklemeDegisti() {
    if (!mounted) return;
    setState(() {
      if (!_bekleme.bekliyor && _hal == EkranHali.hata) _hal = EkranHali.hazir;
    });
  }

  @override
  void initState() {
    super.initState();
    final mesaj = widget.mesaj;
    if (mesaj != null) {
      // İlk karede SnackBar açılamaz; ekran çizildikten sonra gösterilir.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mesaj), behavior: SnackBarBehavior.floating),
        );
      });
    }
  }

  @override
  void dispose() {
    _bekleme.kapat();
    _eposta.dispose();
    _sifre.dispose();
    super.dispose();
  }

  Future<void> _girisYap() async {
    if (_bekleme.bekliyor) return;
    if (!_formAnahtari.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _hal = EkranHali.yukleniyor);

    try {
      final kullanici = await _kimlik.girisYap(
        email: _eposta.text.trim(),
        sifre: _sifre.text,
      );
      if (!mounted) return;
      // E-postası doğrulanmamışsa önce doğrulama ekranı açılır; kod kendiliğinden gönderilmez.
      oturumEkraninaGec(
        context,
        kullanici,
        karsilamaMesaji: 'Tekrar hoş geldin, ${kullanici.ad}!',
      );
    } on ApiHatasi catch (hata) {
      final bekle = hata.bekleSaniye;
      if (bekle != null) _bekleme.baslat(bekle);
      _hataGoster(hata.mesaj);
    } catch (_) {
      _hataGoster('Beklenmeyen bir hata oluştu. Tekrar dene.');
    }
  }

  void _hataGoster(String mesaj) {
    if (!mounted) return;
    setState(() {
      _hal = EkranHali.hata;
      _hataMesaji = mesaj;
    });
  }

  void _sifremiUnuttumEkraninaGit() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SifremiUnuttumEkrani(email: _eposta.text.trim())),
    );
  }

  void _kayitEkraninaGit() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const KayitEkrani()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final yukleniyor = _hal == EkranHali.yukleniyor;
    final bekliyor = _bekleme.bekliyor;
    final yazilar = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formAnahtari,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.eco, size: 64, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 8),
                  Text('DiyetBütçem', textAlign: TextAlign.center, style: yazilar.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Diyet listeni bütçene göre planla.',
                    textAlign: TextAlign.center,
                    style: yazilar.bodyMedium,
                  ),
                  const SizedBox(height: 32),
                  TextFormField(
                    controller: _eposta,
                    decoration: alanGorunumu('E-posta', Icons.mail_outline),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    enabled: !yukleniyor,
                    validator: epostaDogrula,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _sifre,
                    decoration: alanGorunumu(
                      'Şifre',
                      Icons.lock_outline,
                      sonEk: IconButton(
                        tooltip: _sifreGizli ? 'Şifreyi göster' : 'Şifreyi gizle',
                        icon: Icon(_sifreGizli ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _sifreGizli = !_sifreGizli),
                      ),
                    ),
                    obscureText: _sifreGizli,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    enabled: !yukleniyor,
                    validator: (deger) =>
                        (deger == null || deger.isEmpty) ? 'Şifre gerekli.' : null,
                    onFieldSubmitted: (_) => _girisYap(),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: yukleniyor ? null : _sifremiUnuttumEkraninaGit,
                      child: const Text('Şifremi unuttum'),
                    ),
                  ),
                  if (_hal == EkranHali.hata) ...[
                    const SizedBox(height: 8),
                    HataKutusu(
                      mesaj: bekliyor ? bekleMesaji(_bekleme.kalanSaniye) : _hataMesaji,
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    style: anaButonStili,
                    onPressed: (yukleniyor || bekliyor) ? null : _girisYap,
                    child: yukleniyor
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : Text(bekliyor ? 'Bekle (${_bekleme.kalanSaniye} sn)' : 'Giriş yap'),
                  ),
                  const _YaDaAyraci(),
                  GoogleDugmesi(etkin: !yukleniyor, hataGoster: _hataGoster),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: yukleniyor ? null : _kayitEkraninaGit,
                    child: const Text('Hesabın yok mu? Kayıt ol'),
                  ),
                  TextButton(
                    onPressed: () => adresAc(context, gizlilikAdresi),
                    child: const Text('Gizlilik politikası'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _YaDaAyraci extends StatelessWidget {
  const _YaDaAyraci();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('ya da', style: Theme.of(context).textTheme.bodySmall),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}
