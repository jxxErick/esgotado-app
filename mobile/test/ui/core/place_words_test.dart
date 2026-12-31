import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/core/place_words.dart';

import '../../fakes/some_spots.dart';

void main() {
  test('says the place as people do', () {
    final place = somePlace();

    expect(place.ordinal, '4.812º');
    expect(place.spokenPosition, 'Você é o número 4.812 da fila');
    expect(place.aheadWords, '4.811 pessoas na sua frente');
    expect(place.movedWords, 'andou 188');
  });

  test('speaks of one, and of nobody', () {
    expect(somePlace(position: 2).aheadWords, '1 pessoa na sua frente');
    expect(somePlace(position: 1).aheadWords, 'Ninguém na sua frente');
    expect(somePlace(position: 1).ordinal, '1º');
  });
}
