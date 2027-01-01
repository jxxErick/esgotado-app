import 'package:logging/logging.dart';
import 'package:soldout/data/repositories/settings_repository.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/seat_view.dart';

/// Keeps each setting in a line of the database. None is worth an error: when
/// the phone does not cooperate, the app goes on as if it were the first time.
class DatabaseSettingsRepository({required final AppDatabase _database})
    implements SettingsRepository {
  static final _log = Logger('DatabaseSettingsRepository');
  static const _city = 'city';
  static const _seatView = 'seatView';
  static const _gateEvent = 'gate.event';
  static const _gateName = 'gate.name';

  @override
  Future<String> city() async => await _read(_city) ?? '';

  @override
  Future<void> rememberCity(String city) => _write(_city, city);

  @override
  Future<SeatView> seatView() async =>
      SeatView.values.asNameMap()[await _read(_seatView)] ?? .map;

  @override
  Future<void> rememberSeatView(SeatView view) => _write(_seatView, view.name);

  @override
  Future<bool?> wantsNotice(NoticeKind kind) async =>
      bool.tryParse(await _read(_noticeOf(kind)) ?? '');

  @override
  Future<void> rememberNotice(NoticeKind kind, {required bool isWanted}) =>
      _write(_noticeOf(kind), '$isWanted');

  @override
  Future<({String eventId, String gate})> gatePost() async => (
    eventId: await _read(_gateEvent) ?? '',
    gate: await _read(_gateName) ?? '',
  );

  @override
  Future<void> rememberGatePost({
    required String eventId,
    required String gate,
  }) async {
    await _write(_gateEvent, eventId);
    await _write(_gateName, gate);
  }

  static String _noticeOf(NoticeKind kind) => 'notice.${kind.name}';

  Future<String?> _read(String name) async {
    try {
      final setting = await (_database.select(
        _database.settings,
      )..where((setting) => setting.name.equals(name))).getSingleOrNull();
      return setting?.value;
    } on Exception catch (error) {
      _log.warning('The setting $name was not read: ${error.runtimeType}');
      return null;
    }
  }

  Future<void> _write(String name, String value) async {
    try {
      await _database
          .into(_database.settings)
          .insertOnConflictUpdate(
            SettingsCompanion.insert(name: name, value: value),
          );
    } on Exception catch (error) {
      _log.warning('The setting $name was not kept: ${error.runtimeType}');
    }
  }
}
