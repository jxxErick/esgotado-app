import 'package:logging/logging.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

typedef Toggle = Future<void> Function({required bool enable});

/// The screen of the phone, that by itself goes dark before the person is done
/// with it.
class const ScreenService({
  final Toggle _brightness = _brighten,
  final Toggle _wakelock = WakelockPlus.toggle,
}) {
  static final _log = Logger('ScreenService');

  /// As bright as it goes, and always on, for a camera to read what is on it.
  ///
  /// In the background the phone has its own light back by itself, on both
  /// systems. Asking for it there too would lose what the person had.
  Future<void> light() => _turn(on: true);

  /// As the person had it.
  Future<void> dim() => _turn(on: false);

  /// Always on, with the light that it has.
  Future<void> stayAwake() => _try(_wakelock(enable: true));

  Future<void> maySleep() => _try(_wakelock(enable: false));

  Future<void> _turn({required bool on}) =>
      Future.wait([_try(_brightness(enable: on)), _try(_wakelock(enable: on))]);

  /// With less light a ticket still opens the door.
  static Future<void> _try(Future<void> change) async {
    try {
      await change;
    } on Exception catch (error) {
      _log.warning('The screen stays as it was: ${error.runtimeType}');
    }
  }

  static Future<void> _brighten({required bool enable}) {
    final screen = ScreenBrightness.instance;
    return enable
        ? screen.setApplicationScreenBrightness(1)
        : screen.resetApplicationScreenBrightness();
  }
}
