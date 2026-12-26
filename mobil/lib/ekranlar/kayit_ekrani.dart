import 'package:diyetbutcem/bilesenler/google_dugmesi.dart';
import 'package:diyetbutcem/bilesenler/hata_kutusu.dart';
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

/// Yeni hesap oluşturma ekranı. Kayıt başarılıysa sunucu e-postaya doğrulama kodu gönderir,
/// uygulama doğrulama ekranına geçer.
class KayitEkrani extends StatefulWidget {
  const KayitEkrani({super.key});

  @override
  State<KayitEkrani> createState() => _KayitEkraniState();
}

class _KayitEkraniState extends State<KayitEkrani> {
  final _formAnahtari = GlobalKey<FormState>();
  final _adSoyad = TextEditingController();
  final _eposta = TextEditingController();
  final _sifre = TextEditingController();
  final _sifreTekrar = TextEditingController();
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
  void dispose() {
    _bekleme.kapat();
    _adSoyad.dispose();
    _eposta.dispose();
    _sifre.dispose();
    _sifreTekrar.dispose();
    super.dispose();
  }

  Future<void> _kayitOl() async {
    if (_bekleme.bekliyor) return;
    if (!_formAnahtari.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _hal = EkranHali.yukleniyor);

    try {
      final kullanici = await _kimlik.kayitOl(
        adSoyad: _adSoyad.text.trim(),
        email: _eposta.text.trim(),
        sifre: _sifre.text,
      );
      if (!mounted) return;
      oturumEkraninaGec(
        context,
        kullanici,
        karsilamaMesaji: 'Hesabın oluşturuldu. Hoş geldin, ${kullanici.ad}!',
        kodGonderildi: true,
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

  @override
  Widget build(BuildContext context) {
    final yukleniyor = _hal == EkranHali.yukleniyor;
    final bekliyor = _bekleme.bekliyor;

    final gosterGizle = IconButton(
      tooltip: _sifreGizli ? 'Şifreyi göster' : 'Şifreyi gizle',
      icon: Icon(_sifreGizli ? Icons.visibility : Icons.visibility_off),
      onPressed: () => setState(() => _sifreGizli = !_sifreGizli),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Hesap oluştur')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formAnahtari,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _adSoyad,
                  decoration: alanGorunumu('Ad soyad', Icons.person_outline),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  enabled: !yukleniyor,
                  validator: adSoyadDogrula,
                ),
                const SizedBox(height: 16),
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
                  decoration: alanGorunumu('Şifre', Icons.lock_outline, sonEk: gosterGizle)
                      .copyWith(helperText: 'En az 8 karakter'),
                  obscureText: _sifreGizli,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  enabled: !yukleniyor,
                  validator: sifreDogrula,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _sifreTekrar,
                  decoration: alanGorunumu('Şifre (tekrar)', Icons.lock_outline),
                  obscureText: _sifreGizli,
                  textInputAction: TextInputAction.done,
                  enabled: !yukleniyor,
                  validator: (deger) => deger != _sifre.text ? 'Şifreler aynı değil.' : null,
                  onFieldSubmitted: (_) => _kayitOl(),
                ),
                if (_hal == EkranHali.hata) ...[
                  const SizedBox(height: 16),
                  HataKutusu(
                    mesaj: bekliyor ? bekleMesaji(_bekleme.kalanSaniye) : _hataMesaji,
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  style: anaButonStili,
                  onPressed: (yukleniyor || bekliyor) ? null : _kayitOl,
                  child: yukleniyor
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : Text(bekliyor ? 'Bekle (${_bekleme.kalanSaniye} sn)' : 'Kayıt ol'),
                ),
                const _YaDaAyraci(),
                GoogleDugmesi(etkin: !yukleniyor, hataGoster: _hataGoster),
                const SizedBox(height: 16),
                Text(
                  'Kayıttan sonra e-postana 6 haneli bir doğrulama kodu göndereceğiz. Google ile devam edersen '
                  'kod gerekmez. Bütçeni ve alerjilerini sonra profilinden gireceksin.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Kayıt olarak verilerinin gizlilik politikasında anlatıldığı gibi işleneceğini kabul edersin.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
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
