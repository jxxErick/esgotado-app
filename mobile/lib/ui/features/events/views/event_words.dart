import 'package:soldout/domain/models/event.dart';
import 'package:soldout/domain/models/event_category.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/money_words.dart';

extension CategoryWords on EventCategory {
  /// The same names as on the site.
  String get words => switch (this) {
    .show => 'Show',
    .festival => 'Festival',
    .theater => 'Teatro',
    .comedy => 'Comédia',
    .sports => 'Esporte',
    .other => 'Outros',
  };
}

extension EventWords on Event {
  String get place => '$venueName, $city';

  /// The whole ticket in one breath, for who listens to the list.
  String spoken({required DateTime now}) => [
    title,
    startsAt.dayWords(now: now),
    'às ${startsAt.hourWords}',
    place,
    if (priceFrom case final price?) 'a partir de ${price.words}',
    if (hasWaitingRoom) 'com fila',
  ].join(', ');
}

extension EventDetailsWords on EventDetails {
  String whenWords({required DateTime now}) =>
      '${startsAt.dayWords(now: now)}, às ${startsAt.hourWords}';

  String get addressLine => '$address, $city';

  /// What a map needs to find it.
  String get placeOnMap => '$venueName, $addressLine';

  /// What goes to a friend. In the demo there is no [page] to open.
  String invitation({required DateTime now, Uri? page}) => [
    title,
    whenWords(now: now),
    '$venueName, $city',
    if (page != null) '$page',
  ].join('\n');
}
