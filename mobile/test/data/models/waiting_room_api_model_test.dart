import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/waiting_room_api_model.dart';

void main() {
  test('whoever waits hears of the place', () {
    final room = WaitingRoomApiModel.fromJson(const {
      'eventId': 'e1',
      'state': 'WAITING',
      'position': 4812,
      'estimatedWaitSeconds': 961,
      'retryAfterSeconds': 30,
    });

    expect(
      room,
      isA<WaitingApiModel>()
          .having((it) => it.position, 'position', 4812)
          .having((it) => it.estimatedWaitSeconds, 'wait', 961)
          .having((it) => it.retryAfterSeconds, 'retry', 30),
    );
  });

  test('whoever is let in gets the pass', () {
    final room = WaitingRoomApiModel.fromJson(const {
      'eventId': 'e1',
      'state': 'ADMITTED',
      'pass': 'abc',
      'passExpiresAt': '2027-01-10T13:35:00Z',
    });

    expect(
      room,
      isA<AdmittedApiModel>()
          .having((it) => it.pass, 'pass', 'abc')
          .having(
            (it) => it.passExpiresAt,
            'end',
            DateTime.utc(2027, 1, 10, 13, 35),
          ),
    );
  });

  test('a state that this version does not know is no answer at all', () {
    expect(
      () => WaitingRoomApiModel.fromJson(const {
        'eventId': 'e1',
        'state': 'RAFFLED',
      }),
      throwsA(isA<CheckedFromJsonException>()),
    );
  });
}
