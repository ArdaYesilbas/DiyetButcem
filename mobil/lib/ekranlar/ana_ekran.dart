import 'package:diyetbutcem/ekranlar/giris_ekrani.dart';
import 'package:diyetbutcem/modeller/kullanici.dart';
import 'package:diyetbutcem/servisler/kimlik_servisi.dart';
import 'package:flutter/material.dart';

/// Giriş yapınca açılan ana ekran: alttaki dört sekme.
/// Plan, liste ve alışveriş sekmeleri sonraki adımlarda dolacak.
class AnaEkran extends StatefulWidget {
  const AnaEkran({super.key, required this.kullanici, this.karsilamaMesaji});

  final Kullanici kullanici;

  /// Kayıt ya da girişten hemen sonra altta birkaç saniye görünen mesaj.
  /// Uygulama kayıtlı oturumla açıldığında gösterilmez.
  final String? karsilamaMesaji;

  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> {
  int _sekme = 0;

  static const List<String> _basliklar = ['Planım', 'Listelerim', 'Alışveriş', 'Profil'];

  @override
  void initState() {
    super.initState();
    final mesaj = widget.karsilamaMesaji;
    if (mesaj != null) {
      // Ekran çizildikten sonra göster; ilk karede SnackBar açılamaz.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mesaj), behavior: SnackBarBehavior.floating),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_basliklar[_sekme])),
      body: switch (_sekme) {
        0 => _YakindaSekmesi(
            ikon: Icons.calendar_month,
            metin: 'Merhaba ${widget.kullanici.ad}! Haftalık ya da aylık planın burada görünecek.',
          ),
        1 => const _YakindaSekmesi(
            ikon: Icons.receipt_long,
            metin: 'Diyetisyeninin verdiği listeleri buraya ekleyeceksin.',
          ),
        2 => const _YakindaSekmesi(
            ikon: Icons.shopping_cart_outlined,
            metin: 'Planına göre alışveriş listen ve tahmini tutar burada olacak.',
          ),
        _ => _ProfilSekmesi(kullanici: widget.kullanici),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _sekme,
        onDestinationSelected: (secilen) => setState(() => _sekme = secilen),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Planım',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Listelerim',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined),
            selectedIcon: Icon(Icons.shopping_cart),
            label: 'Alışveriş',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

/// Henüz yapılmamış sekmeler için bilgi ekranı.
class _YakindaSekmesi extends StatelessWidget {
  const _YakindaSekmesi({required this.ikon, required this.metin});

  final IconData ikon;
  final String metin;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ikon, size: 64, color: renkler.primary),
            const SizedBox(height: 16),
            Text(
              metin,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Bu bölüm yakında açılacak.',
              style: TextStyle(color: renkler.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hesap bilgileri ve çıkış.
class _ProfilSekmesi extends StatefulWidget {
  const _ProfilSekmesi({required this.kullanici});

  final Kullanici kullanici;

  @override
  State<_ProfilSekmesi> createState() => _ProfilSekmesiState();
}

class _ProfilSekmesiState extends State<_ProfilSekmesi> {
  bool _cikisYapiliyor = false;

  Future<void> _cikisYap() async {
    setState(() => _cikisYapiliyor = true);
    await KimlikServisi().cikisYap();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const GirisEkrani()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final kullanici = widget.kullanici;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          leading: const Icon(Icons.person_outline),
          title: const Text('Ad soyad'),
          subtitle: Text(kullanici.adSoyad),
        ),
        ListTile(
          leading: const Icon(Icons.mail_outline),
          title: const Text('E-posta'),
          subtitle: Text(kullanici.email),
        ),
        ListTile(
          leading: const Icon(Icons.badge_outlined),
          title: const Text('Hesap türü'),
          subtitle: Text(kullanici.adminMi ? 'Yönetici' : 'Üye'),
        ),
        const Divider(height: 32),
        const ListTile(
          leading: Icon(Icons.savings_outlined),
          title: Text('Bütçe, alerjiler ve sevmediklerin'),
          subtitle: Text('Yakında buradan düzenleyebileceksin.'),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: _cikisYapiliyor ? null : _cikisYap,
          icon: const Icon(Icons.logout),
          label: Text(_cikisYapiliyor ? 'Çıkış yapılıyor...' : 'Çıkış yap'),
        ),
      ],
    );
  }
}
