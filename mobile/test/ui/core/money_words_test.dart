import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/ui/core/money_words.dart';

void main() {
  test('is written as in Brazil', () {
    expect(const Money(12000).words, 'R\$\u00a0120,00');
    expect(const Money(123450).words, 'R\$\u00a01.234,50');
    expect(const Money(5).words, 'R\$\u00a00,05');
  });
}
