import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/seat_view.dart';

/// How the person left things the last time.
abstract interface class SettingsRepository {
  /// The city of the events, or an empty text for all of them.
  Future<String> city();

  Future<void> rememberCity(String city);

  /// The way of choosing the seats, which is the map until the person says
  /// otherwise.
  Future<SeatView> seatView();

  Future<void> rememberSeatView(SeatView view);

  /// Whether the person wants the notices of this [kind]. Null until they say.
  Future<bool?> wantsNotice(NoticeKind kind);

  Future<void> rememberNotice(NoticeKind kind, {required bool isWanted});

  /// Where this phone read tickets the last time. The texts are empty until it
  /// does.
  Future<({String eventId, String gate})> gatePost();

  Future<void> rememberGatePost({
    required String eventId,
    required String gate,
  });
}
