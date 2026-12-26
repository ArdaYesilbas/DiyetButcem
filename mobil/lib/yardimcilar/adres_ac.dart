import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Adresi telefonun tarayıcısında açar. Açılamazsa (tarayıcı yoksa) adres altta mesajla gösterilir.
Future<void> adresAc(BuildContext context, String adres) async {
  final messenger = ScaffoldMessenger.of(context);
  var acildi = false;
  try {
    acildi = await launchUrl(Uri.parse(adres), mode: LaunchMode.externalApplication);
  } catch (_) {
    acildi = false;
  }
  if (!acildi) {
    messenger.showSnackBar(
      SnackBar(content: Text('Sayfa açılamadı. Adres: $adres'), behavior: SnackBarBehavior.floating),
    );
  }
}
