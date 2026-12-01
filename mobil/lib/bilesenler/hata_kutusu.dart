import 'package:flutter/material.dart';

/// Formların altında gösterilen hata kutusu.
class HataKutusu extends StatelessWidget {
  const HataKutusu({super.key, required this.mesaj});

  final String mesaj;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: renkler.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: renkler.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(mesaj, style: TextStyle(color: renkler.onErrorContainer)),
          ),
        ],
      ),
    );
  }
}
