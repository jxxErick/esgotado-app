import 'package:soldout/domain/models/ticket.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/date_words.dart';

extension TicketWords on Ticket {
  /// What it costs to be let in with it: a half needs a document. Null when the
  /// app does not know.
  String? get typeWords => switch (type) {
    .full => 'Inteira',
    .half => 'Meia',
    .unknown => null,
  };

  /// "Válido" only when it is, for nobody to go to the gate in vain.
  String? statusWords({required bool isOver}) => switch (status) {
    .used => 'Já usado',
    .valid when isOver => 'Já passou',
    .valid => 'Válido',
    .unknown => null,
  };

  /// "Entrou às 20:14", and null while it did not.
  String? get entryWords => switch ((status, usedAt)) {
    (.used, final at?) => 'Entrou às ${at.hourWords}',
    (.used, null) => 'Já entrou',
    _ => null,
  };

  /// The seat in one breath, for who listens to the screen.
  String spoken({required bool isOver}) => [
    sector,
    'fileira $row',
    'assento $number',
    ?typeWords?.toLowerCase(),
    ?statusWords(isOver: isOver)?.toLowerCase(),
  ].join(', ');
}

extension EventTicketsWords on EventTickets {
  String get place => '$venueName, $city';

  /// "1 ingresso" or "2 ingressos".
  String get countWords => switch (tickets.length) {
    1 => '1 ingresso',
    final count => '$count ingressos',
  };

  /// Who is already in, or null while nobody is.
  String? get usedWords => switch ((used.length, tickets.length)) {
    (0, _) => null,
    (1, 1) => used.first.entryWords,
    (final some, final all) when some == all => 'Os $all já entraram',
    (1, final all) => '1 de $all já entrou',
    (final some, final all) => '$some de $all já entraram',
  };

  /// The whole of it in one breath, for who listens to the list.
  String spoken({required DateTime now}) => [
    title,
    nearDayWords(now: now),
    'às ${startsAt.hourWords}',
    place,
    countWords,
    ?usedWords,
  ].join(', ');

  String nearDayWords({required DateTime now}) =>
      startsAt.nearDayWords(now: now);
}
