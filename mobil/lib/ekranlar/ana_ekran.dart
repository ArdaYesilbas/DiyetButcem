import 'package:diyetbutcem/ekranlar/alisveris_sekmesi.dart';
import 'package:diyetbutcem/ekranlar/listeler_sekmesi.dart';
import 'package:diyetbutcem/ekranlar/plan_sekmesi.dart';
import 'package:diyetbutcem/ekranlar/profil_sekmesi.dart';
import 'package:diyetbutcem/modeller/kullanici.dart';
import 'package:flutter/material.dart';

/// Giriş yapınca açılan ana ekran: alttaki dört sekme (Planım, Listelerim, Alışveriş, Profil).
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

  // Planım'da ya da Alışveriş'te en son açılan plan: sekmeler arasında geçince aynı plan görünsün.
  int? _planId;

  void _planSecildi(int planId) => _planId = planId;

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
        0 => PlanSekmesi(kullanici: _kullanici, secilenPlanId: _planId, planSecildi: _planSecildi),
        1 => const ListelerSekmesi(),
        2 => AlisverisSekmesi(planId: _planId, planSecildi: _planSecildi),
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
