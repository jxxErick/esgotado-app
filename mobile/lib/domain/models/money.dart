/// An amount in reais, in whole cents: fractions would add up to a wrong total.
extension type const Money(int cents) {
  /// The API writes R$ 35,50 as 35.50.
  factory fromReais(num reais) => Money((reais * 100).round());

  /// Null when one of them is not known: a sum without it would be a lie.
  static Money? sumOf(Iterable<Money?> amounts) {
    var cents = 0;
    for (final amount in amounts) {
      if (amount == null) return null;
      cents += amount.cents;
    }
    return Money(cents);
  }

  double get reais => cents / 100;
}
