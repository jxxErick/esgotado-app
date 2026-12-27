import 'dart:math';

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';

/// The piece of a sector that is on the screen, and how close it is. Fingers
/// drag it, pinch it and throw it, and it never leaves the sector.
///
/// At 1 a seat has the size of a finger.
class SeatCamera({required TickerProvider vsync}) extends ChangeNotifier {
  this {
    _motion.addListener(_onMotion);
  }

  /// For who needs the numbers larger.
  static const closest = 2.0;

  /// What is left of the speed after one second.
  static const _friction = 0.03;

  final _motion = AnimationController.unbounded(vsync: vsync);

  /// Where each moment of a [_motion] puts the camera.
  _Shot Function(double value) _path = (_) => (scale: 1, origin: .zero);
  var _isThrown = false;

  /// The window that it looks through, and the whole sector.
  Size _window = .zero;
  Size _sector = .zero;
  Object? _subject;

  _Shot _now = (scale: 1, origin: .zero);

  /// The start of the drag or of the pinch, and what was under the fingers.
  ({double scale, Offset point}) _grabbed = (scale: 1, point: .zero);

  double get scale => _now.scale;

  /// The point of the sector at the corner of the window.
  Offset get origin => _now.origin;

  /// The piece of the sector that is seen.
  Rect get view => origin & _window / scale;

  /// Close enough for a finger to pick one seat and not its neighbor.
  bool get isAtFingerSize => scale > 0.99;

  bool get isMoving => _motion.isAnimating;

  /// The whole sector or, if it is small, the size of a finger.
  double get _farthest => min(
    1,
    min(_window.width / _sector.width, _window.height / _sector.height),
  );

  Offset pointUnder(Offset finger) => origin + finger / scale;

  /// Looks at a sector through a window, both measured by the layout. A new
  /// [subject] opens at its [start]; the same one stays where it was.
  void look(
    Object subject, {
    required Size window,
    required Size sector,
    required Offset Function() start,
  }) {
    if (window.isEmpty || sector.isEmpty) return;
    if (subject == _subject && window == _window && sector == _sector) return;
    _window = window;
    _sector = sector;
    if (subject == _subject) return _move(_now);
    _subject = subject;
    _motion.stop();
    _move(_centeredOn(start()));
  }

  /// The next [look] opens at the start again.
  void forget() => _subject = null;

  /// A finger touched the sector: what was thrown stops. Says whether it was
  /// moving, and then the touch was for that.
  bool hold() {
    if (!isMoving) return false;
    // A move that was asked for goes on to its end.
    if (_isThrown) _motion.stop();
    return true;
  }

  void grab(Offset finger) {
    _motion.stop();
    _grabbed = (scale: scale, point: pointUnder(finger));
  }

  /// What was grabbed goes along with the fingers.
  void drag(Offset finger, {required double zoom}) {
    final next = clampDouble(_grabbed.scale * zoom, _farthest, closest);
    _move((scale: next, origin: _grabbed.point - finger / next));
    // At the edge the finger goes on alone, and there is no way to walk back.
    _grabbed = (scale: _grabbed.scale, point: pointUnder(finger));
  }

  /// Goes on by itself after a drag, slower and slower.
  void fling(Velocity velocity) {
    final Offset(:direction, :distance) = velocity.pixelsPerSecond;
    if (distance < kMinFlingVelocity) return;
    final from = _now;
    final way = Offset.fromDirection(direction);
    _path = (gone) =>
        (scale: from.scale, origin: from.origin - way * gone / from.scale);
    _isThrown = true;
    _motion.animateWith(
      FrictionSimulation(
        _friction,
        0,
        distance,
        // Slower than this it looks still, and a touch is for the seat.
        tolerance: const Tolerance(velocity: 20),
      ),
    );
  }

  /// Comes close, with the point under the finger staying under it.
  void comeCloseTo(Offset finger, {required bool isInstant}) =>
      _go((scale: 1, origin: pointUnder(finger) - finger), isInstant);

  /// Shows a point of the sector, at the size of a finger.
  void show(Offset point, {required bool isInstant}) =>
      _go(_centeredOn(point), isInstant);

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  _Shot _centeredOn(Offset point) =>
      (scale: 1, origin: point - _window.center(.zero));

  void _go(_Shot there, bool isInstant) {
    final from = _now;
    final to = _kept(there);
    if (isInstant) {
      _motion.stop();
      return _move(to);
    }
    _path = (value) => _between(from, to, value);
    _isThrown = false;
    _motion
      ..value = 0
      ..animateTo(1, duration: AppMotion.page, curve: Curves.easeOut);
  }

  void _onMotion() {
    final before = _now;
    _move(_path(_motion.value));
    // Against the edge there is no way to go on.
    if (_isThrown && _motion.value > 0 && _now == before) _motion.stop();
  }

  void _move(_Shot next) {
    final kept = _kept(next);
    if (kept == _now) return;
    _now = kept;
    notifyListeners();
  }

  /// The closest shot with nothing but the sector in it. What does not fill the
  /// window is in the middle of it, right under the stage.
  _Shot _kept(_Shot shot) {
    final scale = clampDouble(shot.scale, _farthest, closest);
    final seen = _window / scale;
    final Offset(:dx, :dy) = shot.origin;
    final spare = _sector.width - seen.width;
    return (
      scale: scale,
      origin: Offset(
        spare <= 0 ? spare / 2 : clampDouble(dx, 0, spare),
        clampDouble(dy, 0, max(0, _sector.height - seen.height)),
      ),
    );
  }

  /// A point that is still in both shots is still on the way too.
  static _Shot _between(_Shot from, _Shot to, double value) {
    final scale = from.scale * pow(to.scale / from.scale, value);
    final isSameSize = (to.scale - from.scale).abs() < 0.001;
    final way = isSameSize
        ? value
        : (1 / scale - 1 / from.scale) / (1 / to.scale - 1 / from.scale);
    return (
      scale: scale,
      origin: from.origin + (to.origin - from.origin) * way,
    );
  }
}

typedef _Shot = ({double scale, Offset origin});
