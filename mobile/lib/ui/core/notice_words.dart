import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/ui/core/date_words.dart';

/// What the phone shows with the app closed: the name of the event has to come
/// first, because there may be room for little more.
extension NoticeWords on Notice {
  String get title => switch (this) {
    TurnNotice() => 'Chegou a sua vez: $eventTitle',
    // A show that starts after midnight is not today.
    EventDayNotice() => 'Daqui a pouco: $eventTitle',
  };

  String get body => switch (this) {
    TurnNotice(:final passUntil) =>
      'Você tem até as ${passUntil.hourWords} para escolher e reservar.',
    EventDayNotice(:final startsAt, :final venueName) =>
      'Às ${startsAt.hourWords}, $venueName.',
  };
}

/// The same on the screens of the app and in the settings of Android.
extension NoticeKindWords on NoticeKind {
  String get words => switch (this) {
    .turn => 'A sua vez na fila',
    .eventDay => 'O dia do evento',
  };

  String get detail => switch (this) {
    .turn => 'Toca quando chega a hora de escolher os assentos',
    .eventDay => 'Toca 3 horas antes de começar',
  };

  /// On the notice itself.
  String get button => switch (this) {
    .turn => 'Escolher assentos',
    .eventDay => 'Abrir ingresso',
  };
}
