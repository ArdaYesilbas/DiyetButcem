import 'package:diyetbutcem/yardimcilar/para.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tam tutarda kuruş yazılmaz, binlikler noktayla ayrılır', () {
    expect(paraYaz(75), '75 ₺');
    expect(paraYaz(1500), '1.500 ₺');
    expect(paraYaz(1000000), '1.000.000 ₺');
  });

  test('kuruşlu tutar virgülle yazılır', () {
    expect(paraYaz(1500.5), '1.500,50 ₺');
    expect(paraYaz(99.99), '99,99 ₺');
  });
}
