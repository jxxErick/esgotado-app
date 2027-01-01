import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Why it sees nothing.
enum CameraProblem {
  /// The app may not use it, until the person says otherwise.
  denied,

  /// The phone has none.
  missing,

  /// It did not open. Another app may have it.
  broken,
}

typedef CameraState = ({
  CameraProblem? problem,

  /// Null where there is no light to turn on.
  bool? isLit,
});

/// What reads the tickets. In the tests and in the demo something else plays
/// its part: nobody points a phone at itself.
abstract interface class QrCamera {
  /// What a QR says, again and again while it is in sight.
  Stream<String> get codes;

  ValueListenable<CameraState> get state;

  /// What it sees. It has to be on the screen before the camera is turned on,
  /// and stays there while there is a problem.
  Widget get picture;

  Future<void> turnOn();

  Future<void> turnOff();

  Future<void> switchLight();

  void dispose();
}
