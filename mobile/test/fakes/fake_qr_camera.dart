import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:soldout/ui/features/gate/views/qr_camera.dart';
import 'package:soldout/ui/features/gate/views/viewfinder.dart';

/// A camera that sees what the test puts in front of it.
class FakeQrCamera({CameraProblem? problem, bool? isLit = false})
    implements QrCamera {
  final _codes = StreamController<String>.broadcast(sync: true);

  @override
  final ValueNotifier<CameraState> state = ValueNotifier((
    problem: problem,
    isLit: isLit,
  ));

  /// In the order that it was turned on and off.
  final turned = <String>[];
  bool isDisposed = false;

  /// What is on the screen in the place of a real picture.
  Widget? seen;

  void see(String code) => _codes.add(code);

  @override
  Stream<String> get codes => _codes.stream;

  @override
  Widget get picture => Viewfinder(
    child: SizedBox.expand(
      child: ColoredBox(color: const Color(0xff2b2620), child: seen),
    ),
  );

  @override
  Future<void> turnOn() async => turned.add('on');

  @override
  Future<void> turnOff() async => turned.add('off');

  @override
  Future<void> switchLight() async =>
      state.value = (problem: null, isLit: !(state.value.isLit ?? true));

  @override
  void dispose() {
    isDisposed = true;
    unawaited(_codes.close());
    state.dispose();
  }
}
