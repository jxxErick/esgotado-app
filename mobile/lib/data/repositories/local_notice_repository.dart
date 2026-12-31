import 'dart:async';

import 'package:soldout/data/repositories/notice_repository.dart';
import 'package:soldout/data/services/notice_service.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/server_clock.dart';

typedef NoticeText = ({String title, String body});

/// Leaves the notices with the phone. It rings by itself, with no internet and
/// with the app closed.
class LocalNoticeRepository({
  required final NoticeService _service,
  required final ServerClock _clock,

  /// The words are of the screens, which nothing here can see.
  required final NoticeText Function(Notice notice) _textOf,
  required final NoticeChannel Function(NoticeKind kind) _channelOf,
}) implements NoticeRepository {
  /// Keeps what comes while the app opens, until there are screens to lead to.
  final _touched = StreamController<NoticeKey>();
  NoticeKey? _opening;

  /// Comes before everything else, for the first screen to be the right one.
  Future<void> open() async {
    final payload = await _service.open(
      channels: NoticeKind.values.map(_channelOf),
      onTouched: (payload) {
        if (_keyIn(payload) case final key?) _touched.add(key);
      },
    );
    if (payload != null) _opening = _keyIn(payload);
  }

  @override
  NoticeKey? get opening => _opening;

  @override
  Stream<NoticeKey> get touched => _touched.stream;

  @override
  Future<NoticeAccess> access(NoticeKind kind) async {
    if (!await _service.isAllowed(_channelOf(kind))) return .denied;
    return kind.mayBeLate || await _service.canBeOnTime() ? .onTime : .late;
  }

  @override
  Future<void> askToNotify() => _service.askToNotify();

  @override
  Future<void> askToBeOnTime() => _service.askToBeOnTime();

  @override
  Future<void> openSettings() => _service.openSettings();

  @override
  Future<void> schedule(Notice notice) async {
    if (!notice.ringsAt.isAfter(_clock.now())) return await cancel(notice.key);
    final (:title, :body) = _textOf(notice);
    await _service.schedule(
      _idOf(notice.key),
      at: _clock.onThisPhone(notice.ringsAt),
      title: title,
      body: body,
      payload: _payloadOf(notice.key),
      channel: _channelOf(notice.kind),
      isOnTime: !notice.kind.mayBeLate && await _service.canBeOnTime(),
    );
  }

  @override
  Future<void> cancel(NoticeKey key) => _service.cancel(_idOf(key));

  @override
  Future<void> cancelAll() => _service.cancelAll();

  static String _payloadOf(NoticeKey key) => '${key.kind.name}:${key.eventId}';

  /// Null for one of another version of the app.
  static NoticeKey? _keyIn(String payload) => switch (payload.split(':')) {
    [final kind, final eventId] => switch (NoticeKind.values
        .asNameMap()[kind]) {
      final kind? => NoticeKey(kind: kind, eventId: eventId),
      null => null,
    },
    _ => null,
  };

  /// The phone knows each notice by a number, and it has to be the same after
  /// the app closes, which `hashCode` does not promise. This is FNV-1a, with
  /// the 31 bits that fit in a positive `int` of Java.
  static int _idOf(NoticeKey key) {
    const start = 0x811c9dc5;
    const prime = 0x01000193;
    var hash = start;
    for (final unit in _payloadOf(key).codeUnits) {
      hash = ((hash ^ unit) * prime) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }
}
