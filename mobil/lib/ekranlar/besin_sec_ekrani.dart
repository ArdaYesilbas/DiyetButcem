import 'package:diyetbutcem/modeller/besin.dart';
import 'package:diyetbutcem/yardimcilar/arama.dart';
import 'package:flutter/material.dart';

/// Besin seçme ekranı: arama kutusu ve besin listesi. Seçilen besinle kapanır (Navigator.pop).
/// Besinler önceden yüklenmiş olarak verilir; arama telefonda yapılır.
class BesinSecEkrani extends StatefulWidget {
  const BesinSecEkrani({super.key, required this.besinler, this.ilkArama = ''});

  final List<Besin> besinler;

  /// Kutuya önceden yazılacak metin (ör. listede yazan besin adı).
  final String ilkArama;

  @override
  State<BesinSecEkrani> createState() => _BesinSecEkraniState();
}

class _BesinSecEkraniState extends State<BesinSecEkrani> {
  late final TextEditingController _kutu = TextEditingController(text: widget.ilkArama);
  late String _aranan = aramaMetni(widget.ilkArama);

  @override
  void dispose() {
    _kutu.dispose();
    super.dispose();
  }

  /// Aramaya uyan besinler: adı aranan sözcükle başlayanlar önce, eşitlerde Türkçe alfabe sırası.
  List<Besin> get _sonuclar {
    if (_aranan.isEmpty) return widget.besinler;
    final eslesen = <(Besin, int, int)>[];
    for (var i = 0; i < widget.besinler.length; i++) {
      final sira = aramaSirasi(aramaMetni(widget.besinler[i].ad), _aranan);
      if (sira >= 0) eslesen.add((widget.besinler[i], sira, i));
    }
    eslesen.sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3));
    return [for (final e in eslesen) e.$1];
  }

  @override
  Widget build(BuildContext context) {
    final sonuclar = _sonuclar;
    final renkler = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Besin seç')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _kutu,
                autofocus: widget.ilkArama.isEmpty,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Besin ara (ör. yoğurt)',
                  border: const OutlineInputBorder(),
                  suffixIcon: _aranan.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Aramayı temizle',
                          onPressed: () {
                            _kutu.clear();
                            setState(() => _aranan = '');
                          },
                          icon: const Icon(Icons.clear),
                        ),
                ),
                onChanged: (metin) => setState(() => _aranan = aramaMetni(metin)),
              ),
            ),
            Expanded(
              child: sonuclar.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Aradığın besin listede yok. Başka bir adla dene ya da en yakın besini seç.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: renkler.onSurfaceVariant),
                      ),
                    )
                  : ListView.builder(
                      itemCount: sonuclar.length,
                      itemBuilder: (context, i) {
                        final besin = sonuclar[i];
                        return ListTile(
                          title: Text(besin.ad),
                          subtitle: Text(besin.grup),
                          onTap: () => Navigator.pop(context, besin),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
