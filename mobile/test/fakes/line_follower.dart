import 'package:soldout/domain/use_cases/follow_line_use_case.dart';

import 'fake_event_repository.dart';
import 'fake_notice_repository.dart';
import 'fake_pending_repository.dart';
import 'fake_settings_repository.dart';
import 'fake_waiting_room_repository.dart';
import 'turn_notifier.dart';

/// Goes along with the line of the test. What the test does not bring is as
/// quiet as it can be.
FollowLineUseCase lineFollower({
  FakeWaitingRoomRepository? line,
  FakePendingRepository? pending,
  FakeEventRepository? events,
  FakeSettingsRepository? settings,
  FakeNoticeRepository? notices,
}) {
  final items = pending ?? FakePendingRepository();
  return FollowLineUseCase(
    line: line ?? FakeWaitingRoomRepository(),
    events: events ?? FakeEventRepository(),
    pending: items,
    notice: turnNotifier(pending: items, settings: settings, notices: notices),
  );
}
