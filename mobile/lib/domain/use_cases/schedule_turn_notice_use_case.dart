import 'package:soldout/data/repositories/notice_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/settings_repository.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/pending_item.dart';

/// Has the phone call the person when their turn comes. The choice is one for
/// all the lines, and holds for the next ones too.
class const ScheduleTurnNoticeUseCase({
  required final PendingRepository _pending,
  required final SettingsRepository _settings,
  required final NoticeRepository _notices,
}) {
  /// Leaves each notice as it should be, and tells how they stand. The person
  /// may have been in the settings of the phone in the meantime.
  Future<NoticeStatus> call() async {
    final status = await _status();
    for (final item in await _pending.watch().first) {
      if (item.kind == .line) await _set(item, isComing: status.isComing);
    }
    return status;
  }

  /// The line has just said something of this [item]. The hour of the turn
  /// changes, and the notice has to go along.
  Future<void> follow(PendingItem item) async {
    await _set(
      item,
      isComing: item.kind == .line && (await _status()).isComing,
    );
  }

  /// There is no turn to wait for: it came, or it will not.
  Future<void> cancel(String eventId) =>
      _notices.cancel(NoticeKey(kind: .turn, eventId: eventId));

  /// The phone asks the person, where it has to.
  Future<NoticeStatus> turnOn() async {
    await _settings.rememberNotice(.turn, isWanted: true);
    await _notices.askToNotify();
    return await call();
  }

  /// Leaves the app for the settings, and goes on when the person is back.
  Future<NoticeStatus> askToBeOnTime() async {
    await _notices.askToBeOnTime();
    return await call();
  }

  Future<NoticeStatus> turnOff() async {
    await _settings.rememberNotice(.turn, isWanted: false);
    return await call();
  }

  Future<NoticeStatus> _status() async => .of(
    .turn,
    choice: await _settings.wantsNotice(.turn),
    access: await _notices.access(.turn),
  );

  Future<void> _set(PendingItem item, {required bool isComing}) =>
      switch (item.place) {
        final place? when isComing => _notices.schedule(
          TurnNotice(
            eventId: item.eventId,
            eventTitle: item.eventTitle,
            turnAt: place.turnAt,
            passUntil: place.passUntil,
          ),
        ),
        _ => cancel(item.eventId),
      };
}
