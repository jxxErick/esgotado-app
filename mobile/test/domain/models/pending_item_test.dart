import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/pending_item.dart';

import '../../fakes/some_pending.dart';
import '../../fakes/some_spots.dart';

void main() {
  DateTime at(int minute) => DateTime.utc(2027, 1, 10, 13, minute);

  final line = somePendingPlace(somePlace(eventId: 'event-3', turnAt: at(20)));
  final pass = somePendingPass(somePass(expiresAt: at(35)));
  final pix = somePending(eventId: 'event-2', expiresAt: at(40));

  test('what ends first comes first, and a line comes after it all', () {
    expect([line, pix, pass].inOrder, [pass, pix, line]);
  });

  test('of two lines, the one whose turn comes first', () {
    final other = somePendingPlace(
      somePlace(eventId: 'event-4', turnAt: at(10)),
    );

    expect([line, other].inOrder, [other, line]);
  });

  test('with seats kept, the pass that led to them is not told', () {
    for (final kind in const <PendingKind>[.hold, .pix, .card]) {
      final seats = somePending(kind: kind, expiresAt: at(45));

      expect([pass, seats, pix].inOrder, [pix, seats]);
    }
  });

  test('only a place in a line does not run out of time', () {
    expect(line.isPastDueAt(at(50)), isFalse);
    expect(pass.isPastDueAt(at(34)), isFalse);
    expect(pass.isPastDueAt(at(35)), isTrue);
    expect(pix.isPastDueAt(at(40)), isTrue);
  });
}
