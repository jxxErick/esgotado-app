import 'package:flutter/foundation.dart';
import 'package:soldout/domain/models/result.dart';

/// Something the person can do on a screen. It knows whether it is running,
/// keeps what came of it, and ignores the second touch while the first is out.
sealed class Command<T> extends ChangeNotifier {
  bool get isRunning => _isRunning;
  var _isRunning = false;

  /// What came of the last run. Empty before the first, and during a new one.
  Result<T>? get result => _result;
  Result<T>? _result;

  var _isDisposed = false;

  Future<void> _run(Future<Result<T>> Function() action) async {
    if (_isRunning) return;
    _isRunning = true;
    _result = null;
    notifyListeners();
    try {
      _result = await action();
    } finally {
      _isRunning = false;
      notifyListeners();
    }
  }

  /// The answer may arrive after the screen has closed: nobody is listening.
  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

/// An action that needs nothing: `submit.execute()`.
final class Command0<T>(final Future<Result<T>> Function() _action)
    extends Command<T> {
  Future<void> execute() => _run(_action);
}

/// An action on something: `load.execute(eventId)`.
final class Command1<T, A>(final Future<Result<T>> Function(A) _action)
    extends Command<T> {
  Future<void> execute(A argument) => _run(() => _action(argument));
}
