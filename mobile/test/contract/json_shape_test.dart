import 'package:flutter_test/flutter_test.dart';

import 'json_shape.dart';

void main() {
  test('tells the names and the types', () {
    expect(
      shapeOf({
        'title': 'Sarau',
        'id': '3f0c1a5e-7b1d-4b9a-9a53-0d9d3f1c2b4a',
        'startsAt': '2035-03-17T00:00:00Z',
        'price': 30.5,
        'queue': false,
        'image': null,
      }),
      '{id: uuid, image: nothing, price: number, queue: yes or no, '
      'startsAt: instant, title: text}',
    );
  });

  test('minds neither the order nor how many there are', () {
    expect(
      shapeOf([
        {'a': 1, 'b': 'x'},
        {'b': 'y', 'a': 2},
      ]),
      shapeOf([
        {'a': 3, 'b': 'z'},
      ]),
    );
  });

  test('shows every kind of item in a list', () {
    expect(shapeOf([1, null, 2]), '[nothing | number]');
    expect(shapeOf(<Object?>[]), '[]');
  });
}
