import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// The camera of a phone, as the package that reads the QRs finds it.
class FakeScanner() extends MobileScannerPlatform {
  final _seen = StreamController<BarcodeCapture?>.broadcast(sync: true);
  final _light = StreamController<TorchState>.broadcast(sync: true);

  /// Of a phone that stands. All of them say it this way.
  static const size = Size(1080, 1920);

  /// What the phone says in place of opening it.
  MobileScannerErrorCode? refusal;

  /// While there is one, the person has not said yet if the app may use it.
  Future<void>? question;
  DeviceOrientation orientation = .portraitUp;
  TorchState light = .off;

  /// What it was asked to do, in order.
  final asked = <String>[];
  StartOptions? options;
  Rect? window;

  void see(List<Barcode> codes) =>
      _seen.add(BarcodeCapture(barcodes: codes, size: size));

  void stumble() =>
      _seen.addError(const MobileScannerException(errorCode: .genericError));

  @override
  Stream<BarcodeCapture?> get barcodesStream => _seen.stream;

  @override
  Stream<TorchState> get torchStateStream => _light.stream;

  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();

  @override
  Widget buildCameraView() => const ColoredBox(color: Color(0xff2b2620));

  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async {
    asked.add('start');
    options = startOptions;
    await question;
    if (refusal case final code?) throw MobileScannerException(errorCode: code);
    return MobileScannerViewAttributes(
      cameraDirection: startOptions.cameraDirection,
      currentTorchMode: light,
      size: size,
      initialDeviceOrientation: orientation,
    );
  }

  @override
  Future<void> stop() async => asked.add('stop');

  @override
  Future<void> toggleTorch() async =>
      _light.add(light = light == .on ? .off : .on);

  @override
  Future<void> updateScanWindow(Rect? window) async => this.window = window;

  @override
  Future<void> dispose() async => asked.add('leave');
}
