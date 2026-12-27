import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/use_cases/sign_out_use_case.dart';

import '../../fakes/fake_hold_repository.dart';
import '../../fakes/fake_seat_repository.dart';
import '../../fakes/fake_session_repository.dart';
import '../../fakes/some_seats.dart';

void main() {
  test('nothing of the person stays on the phone', () async {
    final sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
    final holds = FakeHoldRepository(open: someHold());
    final seats = FakeSeatRepository()..keepChoice('event-2', [aSeat('C7')]);

    await SignOutUseCase(sessions: sessions, holds: holds, seats: seats)();

    expect(sessions.session.value, isNull);
    expect(holds.open.value, isEmpty);
    expect(seats.choiceIn('event-2'), isEmpty);
    // The seats are still kept for them: it is only this phone that forgets.
    expect(holds.released, isEmpty);
  });
}
