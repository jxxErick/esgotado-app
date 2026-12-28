/// What a ticket of the demo costs, counted in cents and in the order that the
/// API does it: the half, then the coupon, then the fee.
class const DemoPrice._(final int _price) {
  factory of(double seat, {required bool isHalf, int percentOff = 0}) {
    final whole = (seat * 100).round();
    return DemoPrice._(
      _share(isHalf ? _share(whole, 50) : whole, 100 - percentOff),
    );
  }

  int get _fee => _share(_price, 10);

  int get total => _price + _fee;

  Map<String, Object?> toJson() => {
    'unitPrice': _price / 100,
    'serviceFee': _fee / 100,
    'total': total / 100,
  };

  static int _share(int cents, int percent) => (cents * percent + 50) ~/ 100;
}
