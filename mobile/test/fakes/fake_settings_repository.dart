import 'package:soldout/data/repositories/settings_repository.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/seat_view.dart';

/// Remembers for as long as the test lasts.
class FakeSettingsRepository({
  var String _city = '',
  var SeatView _seatView = .map,

  /// What the person said about each kind of notice.
  Map<NoticeKind, bool> notices = const {},

  /// Where this phone read tickets the last time.
  var ({String eventId, String gate}) lastPost = (eventId: '', gate: ''),
}) implements SettingsRepository {
  final Map<NoticeKind, bool> notices = {...notices};

  @override
  Future<String> city() async => _city;

  @override
  Future<void> rememberCity(String city) async => _city = city;

  @override
  Future<SeatView> seatView() async => _seatView;

  @override
  Future<void> rememberSeatView(SeatView view) async => _seatView = view;

  @override
  Future<bool?> wantsNotice(NoticeKind kind) async => notices[kind];

  @override
  Future<void> rememberNotice(
    NoticeKind kind, {
    required bool isWanted,
  }) async => notices[kind] = isWanted;

  @override
  Future<({String eventId, String gate})> gatePost() async => lastPost;

  @override
  Future<void> rememberGatePost({
    required String eventId,
    required String gate,
  }) async => lastPost = (eventId: eventId, gate: gate);
}
