import 'package:fake_async/fake_async.dart';

/// A clock that only walks when told to.
///
/// `fakeAsync` alone would hang here: `Stream.timeout` ends on a future of the
/// real zone, which a fake clock never runs. So the real one gets a turn at
/// each step.
class FakeTime() {
  static const _step = Duration(milliseconds: 250);

  final _time = FakeAsync();

  Duration get elapsed => _time.elapsed;

  /// Everything that [body] starts lives on this clock.
  T run<T>(T Function() body) => _time.run((_) => body());

  Future<void> pass(Duration duration) async {
    for (var left = duration; left > Duration.zero; left -= _step) {
      _time.elapse(left < _step ? left : _step);
      await Future<void>.delayed(Duration.zero);
    }
  }
}

/// What came out of a future, as far as the clock has walked.
class Outcome<T>(Future<T> future) {
  this {
    future
        .then<void>((it) => value = it, onError: (Object it) => error = it)
        .ignore();
  }

  T? value;
  Object? error;
}
