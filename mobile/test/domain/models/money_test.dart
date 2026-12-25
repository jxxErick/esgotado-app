import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/money.dart';

void main() {
  test('is in whole cents, whatever the API writes', () {
    expect(Money.fromReais(120).cents, 12000);
    expect(Money.fromReais(35.5).cents, 3550);
    // 0.29 * 100 is 28.999999999999996
    expect(Money.fromReais(0.29).cents, 29);
    expect(Money.fromReais(267.3).cents, 26730);
  });

  test('goes back to reais to be shown', () {
    expect(const Money(3550).reais, 35.5);
  });
}
