import 'package:soldout/domain/use_cases/follow_line_use_case.dart';

import 'fake_event_repository.dart';
import 'fake_pending_repository.dart';
import 'fake_waiting_room_repository.dart';

/// Goes along with the line of the test. What the test does not bring is as
/// quiet as it can be.
FollowLineUseCase lineFollower({
  FakeWaitingRoomRepository? line,
  FakePendingRepository? pending,
  FakeEventRepository? events,
}) => FollowLineUseCase(
  line: line ?? FakeWaitingRoomRepository(),
  events: events ?? FakeEventRepository(),
  pending: pending ?? FakePendingRepository(),
);
