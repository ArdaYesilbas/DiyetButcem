import 'package:flutter/material.dart';

/// Uygulamanın teması. Diyet ve tasarruf çağrışımı için yeşil tonları.
ThemeData uygulamaTemasi(Brightness parlaklik) {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF2E7D32),
      brightness: parlaklik,
    ),
  );
}

/// Formlardaki metin kutularının ortak görünümü.
InputDecoration alanGorunumu(String etiket, IconData ikon, {Widget? sonEk}) {
  return InputDecoration(
    labelText: etiket,
    prefixIcon: Icon(ikon),
    suffixIcon: sonEk,
    border: const OutlineInputBorder(),
  );
}

/// Formlardaki ana butonun yüksekliği: parmakla rahat basılsın.
final ButtonStyle anaButonStili = FilledButton.styleFrom(
  minimumSize: const Size.fromHeight(48),
);
