import 'package:diyetbutcem/bilesenler/hata_kutusu.dart';
import 'package:diyetbutcem/ekranlar/yonlendirme.dart';
import 'package:diyetbutcem/servisler/api_istemci.dart';
import 'package:diyetbutcem/servisler/kimlik_servisi.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:diyetbutcem/yardimcilar/bekleme_sayaci.dart';
import 'package:diyetbutcem/yardimcilar/dogrulayicilar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// "Şifremi unuttum" iki adımdır:
/// 1. E-posta yazılır, kod istenir. Sunucu e-postanın kayıtlı olup olmadığını söylemez.
/// 2. E-postaya gelen kod ve yeni şifre yazılır; şifre değişince kullanıcı doğrudan giriş yapmış olur.
class SifremiUnuttumEkrani extends StatefulWidget {
  const SifremiUnuttumEkrani({super.key, this.email = ''});

  /// Giriş ekranında yazılmış e-posta varsa buraya taşınır.
  final String email;

  @override
  State<SifremiUnuttumEkrani> createState() => _SifremiUnuttumEkraniState();
}

class _SifremiUnuttumEkraniState extends State<SifremiUnuttumEkrani> {
  /// API'deki tekrar gönderme aralığıyla aynı.
  static const int _tekrarGondermeSaniye = 60;

  final _formAnahtari = GlobalKey<FormState>();
  late final _eposta = TextEditingController(text: widget.email);
  final _kod = TextEditingController();
  final _sifre = TextEditingController();
  final _sifreTekrar = TextEditingController();
  final _kimlik = KimlikServisi();

  /// false: 1. adım (e-posta), true: 2. adım (kod ve yeni şifre).
  bool _kodIstendi = false;
  bool _yukleniyor = false;
  bool _sifreGizli = true;
  String? _hataMesaji;

  // "Kodu tekrar gönder" geri sayımı.
  late final BeklemeSayaci _tekrarBekleme = BeklemeSayaci(_sayacDegisti);

  // Sunucu çok fazla deneme (429) ya da yoğunluk (503) bildirirse ana butonun geri sayımı.
  late final BeklemeSayaci _bekleme = BeklemeSayaci(_sayacDegisti);

  void _sayacDegisti() {
    if (!mounted) return;
    setState(() {
      // Süre bitince süreyle ilgili hata mesajı da kalkar.
      if (!_bekleme.bekliyor && _beklemeMesajiGosteriliyor) {
        _hataMesaji = null;
        _beklemeMesajiGosteriliyor = false;
      }
    });
  }

  bool _beklemeMesajiGosteriliyor = false;

  @override
  void dispose() {
    _tekrarBekleme.kapat();
    _bekleme.kapat();
    _eposta.dispose();
    _kod.dispose();
    _sifre.dispose();
    _sifreTekrar.dispose();
    super.dispose();
  }

  String get _email => _eposta.text.trim();

  Future<void> _kodIste({bool tekrar = false}) async {
    if (_yukleniyor || _bekleme.bekliyor) return;
    if (tekrar && _tekrarBekleme.bekliyor) return;
    // İlk istekte yalnızca e-posta alanı vardır; tekrar gönderirken kod alanları boş olabilir.
    if (!tekrar && !_formAnahtari.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _yukleniyor = true;
      _hataMesaji = null;
    });

    try {
      await _kimlik.sifreSifirlamaKoduIste(_email);
      if (!mounted) return;
      setState(() {
        _yukleniyor = false;
        _kodIstendi = true;
      });
      _tekrarBekleme.baslat(_tekrarGondermeSaniye);
      if (tekrar) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Yeni kod istendi.'), behavior: SnackBarBehavior.floating),
        );
      }
    } on ApiHatasi catch (hata) {
      _hataGoster(hata);
    } catch (_) {
      _hataGoster(const ApiHatasi('Beklenmeyen bir hata oluştu. Tekrar dene.'));
    }
  }

  Future<void> _sifreyiDegistir() async {
    if (_yukleniyor || _bekleme.bekliyor) return;
    if (!_formAnahtari.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _yukleniyor = true;
      _hataMesaji = null;
    });

    try {
      final kullanici = await _kimlik.sifreSifirla(
        email: _email,
        kod: _kod.text.trim(),
        yeniSifre: _sifre.text,
      );
      if (!mounted) return;
      oturumEkraninaGec(
        context,
        kullanici,
        karsilamaMesaji: 'Şifren değiştirildi. Hoş geldin, ${kullanici.ad}!',
      );
    } on ApiHatasi catch (hata) {
      _hataGoster(hata);
    } catch (_) {
      _hataGoster(const ApiHatasi('Beklenmeyen bir hata oluştu. Tekrar dene.'));
    }
  }

  void _hataGoster(ApiHatasi hata) {
    if (!mounted) return;
    final bekle = hata.bekleSaniye;
    if (bekle != null) _bekleme.baslat(bekle);
    setState(() {
      _yukleniyor = false;
      _hataMesaji = hata.mesaj;
      _beklemeMesajiGosteriliyor = bekle != null;
    });
  }

  void _epostayiDegistir() {
    setState(() {
      _kodIstendi = false;
      _hataMesaji = null;
      _kod.clear();
      _sifre.clear();
      _sifreTekrar.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Şifremi unuttum')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formAnahtari,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _kodIstendi ? _ikinciAdim(context) : _birinciAdim(context),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _birinciAdim(BuildContext context) {
    return [
      Text(
        'Hesabının e-posta adresini yaz. Şifreni sıfırlaman için 6 haneli bir kod göndereceğiz.',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      const SizedBox(height: 24),
      TextFormField(
        controller: _eposta,
        decoration: alanGorunumu('E-posta', Icons.mail_outline),
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.email],
        autocorrect: false,
        enabled: !_yukleniyor,
        validator: epostaDogrula,
        onFieldSubmitted: (_) => _kodIste(),
      ),
      ..._hataAlani(),
      const SizedBox(height: 24),
      FilledButton(
        style: anaButonStili,
        onPressed: (_yukleniyor || _bekleme.bekliyor) ? null : () => _kodIste(),
        child: _yukleniyor
            ? const _Yukleniyor()
            : Text(_bekleme.bekliyor ? 'Bekle (${sureYaz(_bekleme.kalanSaniye)})' : 'Kod gönder'),
      ),
    ];
  }

  List<Widget> _ikinciAdim(BuildContext context) {
    final gosterGizle = IconButton(
      tooltip: _sifreGizli ? 'Şifreyi göster' : 'Şifreyi gizle',
      icon: Icon(_sifreGizli ? Icons.visibility : Icons.visibility_off),
      onPressed: () => setState(() => _sifreGizli = !_sifreGizli),
    );
    final tekrarMetni = _tekrarBekleme.bekliyor
        ? 'Kodu tekrar gönder (${sureYaz(_tekrarBekleme.kalanSaniye)})'
        : 'Kodu tekrar gönder';

    return [
      Text(
        'Bu e-postayla bir hesap varsa $_email adresine 6 haneli bir kod gönderdik. Kod 15 dakika geçerli. '
        'Gelmediyse gereksiz (spam) klasörüne de bak.',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: _yukleniyor ? null : _epostayiDegistir,
          child: const Text('E-postayı değiştir'),
        ),
      ),
      const SizedBox(height: 8),
      TextFormField(
        controller: _kod,
        decoration: alanGorunumu('Kod', Icons.pin_outlined),
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        enabled: !_yukleniyor,
        validator: kodDogrula,
      ),
      const SizedBox(height: 16),
      TextFormField(
        controller: _sifre,
        decoration: alanGorunumu('Yeni şifre', Icons.lock_outline, sonEk: gosterGizle)
            .copyWith(helperText: 'En az 8 karakter'),
        obscureText: _sifreGizli,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.newPassword],
        enabled: !_yukleniyor,
        validator: sifreDogrula,
      ),
      const SizedBox(height: 16),
      TextFormField(
        controller: _sifreTekrar,
        decoration: alanGorunumu('Yeni şifre (tekrar)', Icons.lock_outline),
        obscureText: _sifreGizli,
        textInputAction: TextInputAction.done,
        enabled: !_yukleniyor,
        validator: (deger) => deger != _sifre.text ? 'Şifreler aynı değil.' : null,
        onFieldSubmitted: (_) => _sifreyiDegistir(),
      ),
      ..._hataAlani(),
      const SizedBox(height: 24),
      FilledButton(
        style: anaButonStili,
        onPressed: (_yukleniyor || _bekleme.bekliyor) ? null : _sifreyiDegistir,
        child: _yukleniyor
            ? const _Yukleniyor()
            : Text(_bekleme.bekliyor
                ? 'Bekle (${sureYaz(_bekleme.kalanSaniye)})'
                : 'Şifremi değiştir'),
      ),
      const SizedBox(height: 12),
      OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: (_yukleniyor || _bekleme.bekliyor || _tekrarBekleme.bekliyor)
            ? null
            : () => _kodIste(tekrar: true),
        child: Text(tekrarMetni),
      ),
    ];
  }

  List<Widget> _hataAlani() {
    final mesaj = _hataMesaji;
    if (mesaj == null) return const [];
    return [const SizedBox(height: 16), HataKutusu(mesaj: mesaj)];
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
