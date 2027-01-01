import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:logging/logging.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:soldout/ui/features/gate/views/qr_camera.dart';
import 'package:soldout/ui/features/gate/views/viewfinder.dart';

/// The camera at the back of the phone. It looks for a QR and nothing else.
class PhoneCamera() implements QrCamera {
  this {
    _scanner.addListener(_follow);
  }

  static final _log = Logger('PhoneCamera');

  final _scanner = MobileScannerController(
    autoStart: false,
    formats: const [.qrCode],
  );

  @override
  final ValueNotifier<CameraState> state = ValueNotifier((
    problem: null,
    isLit: null,
  ));

  /// The person may leave while the camera is still on its way.
  var _isWanted = false;

  @override
  late final Stream<String> codes = _scanner.barcodes
      .handleError((Object error) => _log.warning('A picture was lost: $error'))
      .expand((seen) => [?_aimedAtIn(seen)]);

  @override
  Widget get picture => Viewfinder(
    child: LayoutBuilder(
      builder: (_, room) => MobileScanner(
        controller: _scanner,
        // The camera sees more than it shows, and who comes next may be there
        // with the ticket in hand.
        scanWindow: Offset.zero & room.biggest,
        // The page says what is wrong, and has a way out.
        errorBuilder: (_, _) => const SizedBox.expand(),
        placeholderBuilder: (_) => const SizedBox.expand(),
      ),
    ),
  );

  @override
  Future<void> turnOn() async {
    _isWanted = true;
    // It may be waiting for the person to allow it.
    if (_scanner.value.isStarting) return;
    await _try('start', _scanner.start);
    if (!_isWanted) await turnOff();
  }

  @override
  Future<void> turnOff() {
    _isWanted = false;
    return _try('stop', _scanner.stop);
  }

  @override
  Future<void> switchLight() async {
    if (state.value.isLit == null) return;
    await _try('change its light', _scanner.toggleTorch);
  }

  @override
  void dispose() {
    _scanner.removeListener(_follow);
    unawaited(_try('leave', _scanner.dispose));
    state.dispose();
  }

  void _follow() {
    final MobileScannerState(:isStarting, :error, :torchState) = _scanner.value;
    // Trying again, it forgets what was wrong before it knows better, and the
    // page would blink.
    if (isStarting) return;
    state.value = (
      problem: switch (error?.errorCode) {
        null => null,
        .permissionDenied => .denied,
        .unsupported => .missing,
        _ => .broken,
      },
      isLit: switch (torchState) {
        .on => true,
        .off => false,
        .auto || .unavailable => null,
      },
    );
  }

  /// Of many, it is the one nearest to the middle.
  String? _aimedAtIn(BarcodeCapture seen) {
    // The size is the one of a phone that stands, even when it does not.
    final size = switch (_scanner.value.deviceOrientation) {
      DeviceOrientation.landscapeLeft ||
      DeviceOrientation.landscapeRight => seen.size.flipped,
      DeviceOrientation.portraitUp ||
      DeviceOrientation.portraitDown => seen.size,
    };
    final middle = size.center(.zero);
    return minBy(
      seen.barcodes.where((qr) => qr.rawValue?.isNotEmpty ?? false),
      (qr) => (_middleOf(qr) - middle).distanceSquared,
    )?.rawValue;
  }

  static Offset _middleOf(Barcode qr) =>
      qr.corners.fold(Offset.zero, (sum, corner) => sum + corner) /
      qr.corners.length.toDouble();

  /// Nobody waits for an answer, and the state tells what came of it.
  static Future<void> _try(String what, Future<void> Function() act) async {
    try {
      await act();
    } on Exception catch (error) {
      _log.warning('The camera did not $what: $error');
    }
  }
}
