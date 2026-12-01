import 'package:diyetbutcem/ekranlar/acilis_ekrani.dart';
import 'package:diyetbutcem/tema.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const DiyetButcemUygulamasi());
}

class DiyetButcemUygulamasi extends StatelessWidget {
  const DiyetButcemUygulamasi({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DiyetBütçem',
      debugShowCheckedModeBanner: false,
      theme: uygulamaTemasi(Brightness.light),
      darkTheme: uygulamaTemasi(Brightness.dark),
      // Açılış ekranı kayıtlı oturumu kontrol edip ana ekrana ya da girişe yönlendirir.
      home: const AcilisEkrani(),
    );
  }
}
