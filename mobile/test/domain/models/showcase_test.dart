import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/event_filter.dart';
import 'package:soldout/domain/models/showcase.dart';

import '../../fakes/some_events.dart';

void main() {
  Showcase page(List<int> numbers, {bool hasMore = false}) => Showcase(
    filter: const EventFilter(),
    events: [for (final number in numbers) someEvent(number)],
    listedAt: DateTime.utc(2027),
    hasMore: hasMore,
  );

  test('the next page goes at the end', () {
    final both = page([1, 2], hasMore: true).followedBy(page([3]));

    expect(both.events, [someEvent(1), someEvent(2), someEvent(3)]);
    expect(both.pages, 2);
    expect(both.hasMore, isFalse);
  });

  test('an event that comes in two pages is shown once', () {
    final both = page([
      1,
      2,
    ], hasMore: true).followedBy(page([2, 3], hasMore: true));

    expect(both.events, [someEvent(1), someEvent(2), someEvent(3)]);
    expect(both.hasMore, isTrue);
  });
}
