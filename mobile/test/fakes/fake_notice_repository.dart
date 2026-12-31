import 'dart:async';

import 'package:soldout/data/repositories/notice_repository.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';

/// A phone that keeps the notices, as far as its person lets it.
class FakeNoticeRepository({
  /// What the phone lets the app do now.
  var NoticeAccess allows = .onTime,

  /// What it lets after asking the person. Without it, nothing changes.
  var NoticeAccess? allowsAfterAsking,

  /// The same, after the page of the alarms.
  var NoticeAccess? allowsAfterAlarms,
  @override final NoticeKey? opening,
}) implements NoticeRepository {
  final scheduled = <NoticeKey, Notice>{};
  final asked = <String>[];

  /// Holds the person at the question of the phone until it completes.
  Future<void>? delay;

  final _touched = StreamController<NoticeKey>.broadcast(sync: true);

  void touch(NoticeKey key) => _touched.add(key);

  @override
  Stream<NoticeKey> get touched => _touched.stream;

  @override
  Future<NoticeAccess> access(NoticeKind kind) async =>
      allows == .late && kind.mayBeLate ? .onTime : allows;

  @override
  Future<void> askToNotify() async {
    asked.add('to notify');
    await delay;
    allows = allowsAfterAsking ?? allows;
  }

  @override
  Future<void> askToBeOnTime() async {
    asked.add('to be on time');
    allows = allowsAfterAlarms ?? allows;
  }

  @override
  Future<void> openSettings() async => asked.add('for the settings');

  @override
  Future<void> schedule(Notice notice) async => scheduled[notice.key] = notice;

  @override
  Future<void> cancel(NoticeKey key) async => scheduled.remove(key);

  @override
  Future<void> cancelAll() async => scheduled.clear();
}
