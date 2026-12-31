import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/wallet.dart';

part 'tickets_state.freezed.dart';

@freezed
class const TicketsState({
  /// When somebody last came to look: what is today, and what is over, follow
  /// from it.
  required final DateTime now,

  /// Null until the phone reads what it has.
  final Wallet? wallet,

  /// Whether there is somebody to ask for.
  final bool isIn = false,

  /// Why the last question had no answer.
  final Failure? failure,

  /// How the notice of the day of the event stands. Null until it is known.
  final NoticeStatus? reminder,
}) with _$TicketsState {
  List<EventTickets> get ahead => wallet?.aheadOf(now) ?? const [];

  List<EventTickets> get behind => wallet?.behind(now) ?? const [];

  /// Only the phone is missing. On the day itself the person is on their way,
  /// and it is not the time for it.
  bool get isReminderOffered =>
      reminder == .unasked &&
      (ahead.firstOrNull?.reminder?.ringsAt.isAfter(now) ?? false);
}
