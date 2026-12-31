import 'package:soldout/domain/models/notice.dart';

/// What the phone lets the app do.
enum NoticeAccess() {
  denied,

  /// It notifies, but not at the hour, for a notice that cannot be late:
  /// Android gathers the alarms of everybody, and one of them may wait for an
  /// hour or more.
  late,
  onTime,
}

/// How a kind of notice stands. It takes two to have one: the person and the
/// phone.
enum NoticeStatus() {
  off,

  /// The phone does not let it through, and the person has not said anything of
  /// it yet.
  unasked,

  /// The person wants it, and the phone does not let it through.
  blocked,

  /// It comes, but it may be late.
  late,
  on;

  /// The [choice] of the person is null until they make one.
  factory of(
    NoticeKind kind, {
    required bool? choice,
    required NoticeAccess access,
  }) => switch (access) {
    _ when !(choice ?? kind.isWantedAtFirst) => off,
    .denied => choice == null ? unasked : blocked,
    .late => late,
    .onTime => on,
  };

  /// Whether there will be a notice at all.
  bool get isComing => switch (this) {
    off || unasked || blocked => false,
    late || on => true,
  };
}
