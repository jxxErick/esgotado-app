import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/remind_of_events_use_case.dart';

import 'fake_notice_repository.dart';
import 'fake_settings_repository.dart';
import 'fake_ticket_repository.dart';

/// Reminds of the events of the test. What the test does not bring is as quiet
/// as it can be.
RemindOfEventsUseCase eventReminder({
  FakeTicketRepository? tickets,
  FakeSettingsRepository? settings,
  FakeNoticeRepository? notices,
  ServerClock? clock,
}) => RemindOfEventsUseCase(
  tickets: tickets ?? FakeTicketRepository(),
  settings: settings ?? FakeSettingsRepository(),
  notices: notices ?? FakeNoticeRepository(),
  clock: clock ?? ServerClock(),
);
