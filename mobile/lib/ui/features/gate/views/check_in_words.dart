import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/ui/core/date_words.dart';

extension CheckInWords on CheckIn {
  /// What has to be read from far away.
  String get word => switch (this) {
    ValidCheckIn() => 'Válido',
    AlreadyUsedCheckIn() => 'Já usado',
    InvalidCheckIn() => 'Inválido',
    UnansweredCheckIn() => 'Sem resposta',
    DoubtfulCheckIn() => 'Confira',
  };

  /// What rules the answer, one line each.
  List<String> headlines({required DateTime now}) => switch (this) {
    ValidCheckIn(ticket: CheckedTicket(:final sector, :final placeWords)) => [
      sector,
      placeWords,
    ],
    AlreadyUsedCheckIn(:final enteredAt, :final gate) => [
      'Entrou ${enteredAt._entryWords(now: now)}',
      'pelo $gate',
    ],
    InvalidCheckIn(:final reason) => [
      reason ?? 'Este QR não é um ingresso do Esgotado.',
    ],
    UnansweredCheckIn() => const ['Não deixe entrar ainda.', 'Leia de novo.'],
    DoubtfulCheckIn() => const ['Se é a mesma pessoa,', 'pode entrar.'],
  };

  /// What else may help to decide.
  List<String> details({required DateTime now}) => switch (this) {
    ValidCheckIn() => const [],
    AlreadyUsedCheckIn(:final ticket) => [ticket.words],
    DoubtfulCheckIn(:final ticket, :final readAt) => [
      readAt._unansweredWords,
      ticket.words,
    ],
    InvalidCheckIn(otherEvent: (:final title, :final startsAt)?) => [
      title,
      startsAt.nearWhenWords(now: now),
    ],
    InvalidCheckIn() => const [],
    UnansweredCheckIn(:final reason) => [?reason],
  };

  /// Whoever may go in with a half has something else to show.
  bool get needsDocument => switch (this) {
    ValidCheckIn(:final ticket) ||
    DoubtfulCheckIn(:final ticket) => ticket.type == .half,
    _ => false,
  };

  /// "Lido às 20:14:07. Aponte para o próximo."
  String footWords({required DateTime at}) => [
    'Lido às ${at.exactHourWords}.',
    // With no answer, it is the same one that comes next.
    if (this is! UnansweredCheckIn) 'Aponte para o próximo.',
  ].join(' ');
}

extension CheckedTicketWords on CheckedTicket {
  /// "Fileira C, assento 8"
  String get placeWords => 'Fileira $row, assento $number';

  /// "Cadeira Inferior, fileira C, assento 8"
  String get words => '$sector, fileira $row, assento $number';
}

extension on DateTime {
  /// "às 20:14", or "ontem às 23:50" for who came in before midnight.
  String _entryWords({required DateTime now}) =>
      isOnDayOf(now) ? 'às $hourWords' : momentWords(now: now);

  String get _unansweredWords =>
      'Este aparelho leu este ingresso às $hourWords e ficou sem resposta.';
}
