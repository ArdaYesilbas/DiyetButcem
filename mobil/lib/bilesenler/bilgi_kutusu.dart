import 'package:flutter/material.dart';

/// Formların altında gösterilen bilgi kutusu ("Yeni kodu gönderdik" gibi olumlu mesajlar için).
class BilgiKutusu extends StatelessWidget {
  const BilgiKutusu({super.key, required this.mesaj});

  final String mesaj;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: renkler.primaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle_outline, color: renkler.onPrimaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(mesaj, style: TextStyle(color: renkler.onPrimaryContainer)),
          ),
        ],
      ),
    );
  }
}
