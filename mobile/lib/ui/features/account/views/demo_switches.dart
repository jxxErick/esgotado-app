import 'package:flutter/foundation.dart';

/// What can be changed in the demo, for whoever wants to see how the app does
/// in each case. Nobody can in the real one.
class const DemoSwitches({
  required final ValueNotifier<bool> internet,

  /// Everybody buying at the same time, until there is nothing left.
  required final ValueNotifier<bool> crowd,

  /// Makes the line of the person end soon.
  required final VoidCallback? onHurryLines,

  /// Somebody else to be: who buys, or who is at the gate.
  required final VoidCallback? onChangePerson,
});
