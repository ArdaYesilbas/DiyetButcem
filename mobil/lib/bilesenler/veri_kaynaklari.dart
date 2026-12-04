import 'package:flutter/material.dart';

/// Besin değerlerinin ve fiyatların kaynakları. TürKomp verisi kaynak gösterilerek kullanılabilir;
/// adres seçilip kopyalanabilsin diye metin seçilebilir.
Future<void> veriKaynaklariniGoster(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Veri kaynakları'),
      content: const SingleChildScrollView(
        child: SelectableText(
          'Besin değerleri\n'
          "Türkiye'ye özgü besinler (ekmekler, peynirler, süt ve yoğurt, bulgur, simit, zeytin...): "
          'TürKomp, Ulusal Gıda Kompozisyon Veri Tabanı, versiyon 1.0, '
          'https://turkomp.tarimorman.gov.tr/\n'
          'Diğer besinler: USDA FoodData Central, SR Legacy, https://fdc.nal.usda.gov/\n\n'
          'Fiyatlar\n'
          'https://marketfiyati.org.tr/ sitesindeki zincir market fiyatlarının ortancası. '
          'Kaynağı bulunamayan besinin fiyatı gösterilmez.\n\n'
          'Değerler 100 g yenilebilir kısım içindir; karbonhidrata lif dahil değildir. '
          'DiyetBütçem diyetisyenin yerine geçmez.',
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat')),
      ],
    ),
  );
}
