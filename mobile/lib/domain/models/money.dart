/// An amount in reais, in whole cents: fractions would add up to a wrong total.
extension type const Money(int cents) {
  /// The API writes R$ 35,50 as 35.50.
  factory fromReais(num reais) => Money((reais * 100).round());

  double get reais => cents / 100;
}
