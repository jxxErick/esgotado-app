import 'package:soldout/domain/use_cases/schedule_turn_notice_use_case.dart';

import 'fake_notice_repository.dart';
import 'fake_pending_repository.dart';
import 'fake_settings_repository.dart';

/// Has the phone of the test call at the turn. What the test does not bring is
/// as quiet as it can be.
ScheduleTurnNoticeUseCase turnNotifier({
  FakePendingRepository? pending,
  FakeSettingsRepository? settings,
  FakeNoticeRepository? notices,
}) => ScheduleTurnNoticeUseCase(
  pending: pending ?? FakePendingRepository(),
  settings: settings ?? FakeSettingsRepository(),
  notices: notices ?? FakeNoticeRepository(),
);
