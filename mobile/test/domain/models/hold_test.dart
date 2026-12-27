import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/hold.dart';

import '../../fakes/some_seats.dart';

void main() {
  final hold = someHold(expiresAt: DateTime.utc(2027, 1, 10, 13, 34));

  test('is open until its time is up', () {
    expect(hold.at(DateTime.utc(2027, 1, 10, 13, 33, 59)), hold);

    final after = hold.at(DateTime.utc(2027, 1, 10, 13, 34));
    expect(after.status, HoldStatus.expired);
    expect(after.isOpen, isFalse);
    expect(after.seats, isEmpty);
  });

  test('one that was paid does not expire', () {
    final paid = hold.copyWith(status: .paid);

    expect(paid.at(DateTime.utc(2027, 1, 11)), paid);
  });
}
