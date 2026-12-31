import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';

/// What the phone tells the person at an hour that is known beforehand. Today
/// it is the phone that keeps it; a push from the server would come by here
/// too.
abstract interface class NoticeRepository {
  /// It is up to the person, who may change it at any time in the settings of
  /// the phone.
  Future<NoticeAccess> access(NoticeKind kind);

  /// Where the phone asks before letting an app notify, this is when it does.
  /// After a no, it may not ask again.
  Future<void> askToNotify();

  /// Opens the page of the phone that lets an app ring at the exact hour, and
  /// ends when the person is back.
  Future<void> askToBeOnTime();

  /// Opens the page of the phone where the person can change their mind.
  Future<void> openSettings();

  /// In the place of the one with the same key. One whose hour has passed is
  /// not for telling anymore.
  Future<void> schedule(Notice notice);

  /// Even one that is on the screen already.
  Future<void> cancel(NoticeKey key);

  Future<void> cancelAll();

  /// The one that opened the app, when one did.
  NoticeKey? get opening;

  /// The ones that are touched with the app open.
  Stream<NoticeKey> get touched;
}
