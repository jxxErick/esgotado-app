import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/event_category_api_model.dart';
import 'package:soldout/data/models/showcase_event_api_model.dart';

void main() {
  const json = <String, Object?>{
    'id': '00000000-0000-4000-8000-000000000001',
    'title': 'Forró do Sertão',
    'category': 'SHOW',
    'startsAt': '2035-03-18T01:00:00Z',
    'venueName': 'Casa do Baião',
    'city': 'João Pessoa',
    'priceFrom': 50.0,
    'waitingRoomEnabled': false,
  };

  test('a category from after this app was built breaks nothing', () {
    final event = ShowcaseEventApiModel.fromJson({
      ...json,
      'category': 'OPERA',
    });

    expect(event.category, EventCategoryApiModel.unknown);
  });

  test('there may be no price', () {
    final event = ShowcaseEventApiModel.fromJson({...json, 'priceFrom': null});

    expect(event.priceFrom, isNull);
  });

  test('a price with no cents is a price', () {
    final event = ShowcaseEventApiModel.fromJson({...json, 'priceFrom': 50});

    expect(event.priceFrom, 50.0);
  });

  test('a field that went missing is told by its name', () {
    expect(
      () => ShowcaseEventApiModel.fromJson({...json}..remove('title')),
      throwsA(
        isA<CheckedFromJsonException>()
            .having(
              (error) => error.className,
              'class',
              'ShowcaseEventApiModel',
            )
            .having((error) => error.key, 'key', 'title'),
      ),
    );
  });
}
