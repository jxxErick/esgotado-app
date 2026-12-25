import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/event_filter.dart';

void main() {
  test('asks for nothing at first', () {
    const filter = EventFilter();

    expect(filter.isPlain, isTrue);
    expect(filter.isEmpty, isTrue);
  });

  test('a city still is the list that the app opens with', () {
    const filter = EventFilter(city: 'Recife');

    expect(filter.isPlain, isTrue);
    expect(filter.isEmpty, isFalse);
  });

  test('spaces ask for nothing', () {
    expect(const EventFilter(text: '  ').isEmpty, isTrue);
  });

  test('a text or a category do', () {
    expect(const EventFilter(text: 'rock').isPlain, isFalse);
    expect(const EventFilter(category: .show).isPlain, isFalse);
  });

  test('two that ask for the same are the same', () {
    expect(
      const EventFilter(text: 'rock', city: 'Recife'),
      const EventFilter(city: 'Recife').copyWith(text: 'rock'),
    );
  });
}
