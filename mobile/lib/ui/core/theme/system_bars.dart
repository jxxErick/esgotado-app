import 'package:flutter/services.dart';

/// The app paints behind the bars of the system, so it is the app that says how
/// their icons stand out.
abstract final class SystemBars {
  /// Dark icons, for the paper.
  static const onPaper = SystemUiOverlayStyle(
    statusBarColor: _clear,
    statusBarIconBrightness: .dark,
    statusBarBrightness: .light,
    systemNavigationBarColor: _clear,
    systemNavigationBarIconBrightness: .dark,
    systemNavigationBarContrastEnforced: false,
  );

  /// Light icons at the bottom, for a color that goes down to the edge. The
  /// ones at the top follow the bar of the app.
  static const onColor = SystemUiOverlayStyle(
    systemNavigationBarColor: _clear,
    systemNavigationBarIconBrightness: .light,
    systemNavigationBarContrastEnforced: false,
  );

  static const _clear = Color(0x00000000);
}
