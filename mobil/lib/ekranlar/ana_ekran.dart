import 'package:diyetbutcem/ekranlar/profil_sekmesi.dart';
import 'package:diyetbutcem/modeller/kullanici.dart';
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

  // Profilde ad soyad değişirse karşılama metni de güncel adı kullansın.
  late Kullanici _kullanici = widget.kullanici;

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
            metin: 'Merhaba ${_kullanici.ad}! Haftalık ya da aylık planın burada görünecek.',
          ),
        1 => const _YakindaSekmesi(
            ikon: Icons.receipt_long,
            metin: 'Diyetisyeninin verdiği listeleri buraya ekleyeceksin.',
          ),
        2 => const _YakindaSekmesi(
            ikon: Icons.shopping_cart_outlined,
            metin: 'Planına göre alışveriş listen ve tahmini tutar burada olacak.',
          ),
        _ => ProfilSekmesi(
            kullanici: _kullanici,
            adSoyadDegisti: (adSoyad) =>
                setState(() => _kullanici = _kullanici.adSoyadIle(adSoyad)),
          ),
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
