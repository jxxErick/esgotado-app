import 'package:soldout/data/repositories/notice_repository.dart';
import 'package:soldout/data/repositories/settings_repository.dart';
import 'package:soldout/data/repositories/ticket_repository.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/server_clock.dart';

/// Has the phone tell, a few hours before, that there is a ticket to use.
class const RemindOfEventsUseCase({
  required final TicketRepository _tickets,
  required final SettingsRepository _settings,
  required final NoticeRepository _notices,
  required final ServerClock _clock,
}) {
  /// Leaves each reminder as it should be, and tells how they stand. The
  /// tickets change, and so does what the person and the phone think of it.
  Future<NoticeStatus> call() async {
    final status = NoticeStatus.of(
      .eventDay,
      choice: await _settings.wantsNotice(.eventDay),
      access: await _notices.access(.eventDay),
    );
    final wallet = await _tickets.watch().first;
    // What is over has nothing scheduled anymore.
    for (final event in wallet.aheadOf(_clock.now())) {
      await switch (event.reminder) {
        final reminder? when status.isComing => _notices.schedule(reminder),
        _ => _notices.cancel(
          NoticeKey(kind: .eventDay, eventId: event.eventId),
        ),
      };
    }
    return status;
  }

  /// The phone asks the person, where it has to.
  Future<NoticeStatus> turnOn() async {
    await _settings.rememberNotice(.eventDay, isWanted: true);
    await _notices.askToNotify();
    return await call();
  }

  Future<NoticeStatus> turnOff() async {
    await _settings.rememberNotice(.eventDay, isWanted: false);
    return await call();
  }
}
