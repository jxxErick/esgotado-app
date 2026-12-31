import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/ui/core/notice_words.dart';

void main() {
  // In the hour of the phone, wherever this test runs.
  test('the turn says until when it is worth it', () {
    final notice = TurnNotice(
      eventId: 'event-1',
      eventTitle: 'Noite do Rock',
      turnAt: DateTime(2027, 1, 10, 10, 20),
      passUntil: DateTime(2027, 1, 10, 10, 35),
    );

    expect(notice.title, 'Chegou a sua vez: Noite do Rock');
    expect(notice.body, 'Você tem até as 10:35 para escolher e reservar.');
  });

  test('the day of the event says when and where', () {
    final notice = EventDayNotice(
      eventId: 'event-1',
      eventTitle: 'Noite do Rock',
      venueName: 'Arena Recife',
      startsAt: DateTime(2027, 1, 16, 21),
    );

    expect(notice.title, 'Daqui a pouco: Noite do Rock');
    expect(notice.body, 'Às 21:00, Arena Recife.');
  });

  test('each kind has a name of its own', () {
    expect({
      for (final kind in NoticeKind.values) kind.words,
    }, hasLength(NoticeKind.values.length));
  });
}
