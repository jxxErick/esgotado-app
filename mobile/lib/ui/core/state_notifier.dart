import 'package:flutter/foundation.dart';

/// What every ViewModel does with its state: keeps one at a time, and tells
/// when it is another.
abstract class StateNotifier<S>(var S _state) extends ChangeNotifier {
  var _isDisposed = false;

  S get state => _state;

  /// An answer may arrive after the screen has closed: it is of no use anymore.
  @protected
  set state(S next) {
    if (_isDisposed || next == _state) return;
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
