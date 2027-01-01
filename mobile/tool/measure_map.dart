import 'dart:math';
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:soldout/app.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/start_app.dart';
import 'package:soldout/demo/demo_camera.dart';
import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_events.dart';
import 'package:soldout/demo/demo_http_client.dart';
import 'package:soldout/demo/demo_login_page_service.dart';
import 'package:soldout/ui/features/seats/views/seats_screen.dart';
import 'package:soldout/ui/features/seats/views/sector_map.dart';

/// Measures RNFM06 of docs/mobile/01-requirements.md. Opens the demo at its
/// stand of 5,000 seats, moves the map as a hand does, with people buying in
/// the meantime, and tells in the log how long the frames took:
///
///     fvm flutter run --profile --flavor demo -t tool/measure_map.dart
///
/// In debug the app is many times slower, and its numbers mean nothing.
Future<void> main() async {
  await startApp(
    AppConfig.demo(),
    network: DemoHttpClient(),
    loginPage: DemoLoginPageService(),
    openCamera: DemoCamera.new,
  );
  final meter = _Meter();
  final hand = _Hand(await _openTheStand());
  const mode = kProfileMode || kReleaseMode ? '' : ' (DEBUG: DOES NOT COUNT)';
  final Size(:width, :height) = hand.glass.size;
  debugPrint(
    'RNFM06$mode: a map of ${width.round()} by ${height.round()}, '
    'on a screen of ${meter.pace.round()} Hz',
  );
  for (final MapEntry(key: what, value: move) in {
    'drag and throw': hand.dragAndThrow,
    'the same, from farther away': () => hand.dragAndThrow(zoom: 0.3),
    'closer and farther': hand.closerAndFarther,
  }.entries) {
    await hand.start();
    await move();
    debugPrint('RNFM06 | $what | ${await meter.tell(hand.moves)}');
  }
  debugPrint('RNFM06: done');
}

Future<Element> _openTheStand() async {
  bool isTheStadium(DemoEvent event) =>
      event.venue.sectors.any((it) => it.rows * it.seatsPerRow == 5000);
  final stadium = demoEvents.firstWhere(isTheStadium);
  final stand = stadium.sectorId(stadium.venue.sectors.length - 1);
  if ((await _waitFor<SoldoutApp>()).widget case SoldoutApp(:final router)) {
    router.go('/eventos/${stadium.id}/assentos?setor=$stand');
  }
  final screen = await _waitFor<SeatsScreen>();
  // The way in has to end before.
  await Future<void>.delayed(const Duration(seconds: 2));
  // Who has already used the demo may have left it in the list.
  if (screen.widget case SeatsScreen(:final viewModel)) viewModel.show(.map);
  return await _waitFor<SectorMap>();
}

Future<Element> _waitFor<T extends Widget>() async {
  Element? found;
  void look(Element element) =>
      element.widget is T ? found = element : element.visitChildren(look);
  while (true) {
    await WidgetsBinding.instance.endOfFrame;
    WidgetsBinding.instance.rootElement?.visitChildren(look);
    if (found case final found?) return found;
  }
}

/// The first frame of one move and the last one, by their numbers.
typedef _Move = ({int first, int last});

/// Two fingers over the map. They move once a frame, as on a phone.
class _Hand(final Element _map) {
  static const _pinch = Duration(milliseconds: 700);
  static const _swipe = Duration(milliseconds: 350);

  /// After a late frame, the next ones wait for the screen to take it, and that
  /// counts as time to paint. A hand that stops for a moment puts an end to it.
  static const _rest = Duration(milliseconds: 120);

  /// Since the last [start].
  final moves = <_Move>[];

  late final _watch = Stopwatch()..start();
  late final Rect glass = switch (_map.renderObject) {
    final RenderBox box => box.localToGlobal(.zero) & box.size,
    _ => throw StateError('There is no map'),
  };
  late final double _reach = glass.size.shortestSide / 2 - 10;

  int get _currentFrame =>
      WidgetsBinding.instance.platformDispatcher.frameData.frameNumber;

  /// The middle of the stand, with the seats at the size of a finger.
  Future<void> start() async {
    if (_map.widget case SectorMap(:final drawing, :final camera)) {
      camera.show(drawing.size.center(.zero), isInstant: true);
    }
    await Future<void>.delayed(const Duration(seconds: 1));
    moves.clear();
  }

  /// To every side, and half of the times the map goes on by itself.
  Future<void> dragAndThrow({double zoom = 1}) async {
    if (zoom < 1) await _zoom(from: _reach, to: _reach * zoom);
    for (var turn = 0; turn < 12; turn++) {
      final isThrown = turn.isOdd;
      final way = Offset.fromDirection(turn * 5 * pi / 6, _reach);
      await _move(
        _swipe,
        (t) => [glass.center + way * (1 - 2 * t)],
        rest: isThrown ? .zero : _rest,
      );
      if (isThrown) await _move(_swipe, (_) => const []);
    }
  }

  /// From the whole stand to twice the size of a finger, and back.
  Future<void> closerAndFarther() async {
    for (var turn = 0; turn < 3; turn++) {
      await _zoom(from: _reach, to: 20);
      await _zoom(from: _reach, to: 20);
      await _zoom(from: 20, to: _reach);
      await _zoom(from: 20, to: _reach);
    }
  }

  Future<void> _zoom({required double from, required double to}) =>
      _move(_pinch, (t) {
        final apart = Offset.fromDirection(-pi / 4, from + (to - from) * t);
        return [glass.center - apart, glass.center + apart];
      });

  /// Puts the fingers down, takes them wherever [at] says from 0 to 1, lifts
  /// them and rests.
  Future<void> _move(
    Duration time,
    List<Offset> Function(double t) at, {
    Duration rest = _rest,
  }) async {
    final first = _currentFrame;
    final start = _watch.elapsed;
    var places = at(0);
    for (final (finger, place) in places.indexed) {
      _send(
        PointerDownEvent(
          pointer: _idOf(finger),
          timeStamp: start,
          position: place,
        ),
      );
    }
    for (var spent = Duration.zero; spent < time;) {
      await WidgetsBinding.instance.endOfFrame;
      spent = _watch.elapsed - start;
      final next = at(min(1, spent.inMicroseconds / time.inMicroseconds));
      for (final (finger, place) in next.indexed) {
        _send(
          PointerMoveEvent(
            pointer: _idOf(finger),
            timeStamp: _watch.elapsed,
            position: place,
            delta: place - places[finger],
          ),
        );
      }
      places = next;
    }
    for (final (finger, place) in places.indexed) {
      _send(
        PointerUpEvent(
          pointer: _idOf(finger),
          timeStamp: _watch.elapsed,
          position: place,
        ),
      );
    }
    moves.add((first: first + 1, last: _currentFrame));
    await Future<void>.delayed(rest);
  }

  /// Far from the ones that the phone gives to real fingers.
  int _idOf(int finger) => 1000 + finger;

  void _send(PointerEvent event) =>
      GestureBinding.instance.handlePointerEvent(event);
}

/// Keeps the time of the frames.
class _Meter() {
  this {
    WidgetsBinding.instance.addTimingsCallback((news) {
      for (final frame in news) {
        _frames[frame.frameNumber] = frame;
      }
    });
  }

  static const _budget = Duration(milliseconds: 16);

  final _frames = <int, FrameTiming>{};

  double get pace => PlatformDispatcher.instance.displays.first.refreshRate;

  Future<String> tell(List<_Move> moves) async {
    // The engine tells the times in packs, once a second.
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    final byMove = [
      for (final (:first, :last) in moves)
        [for (var number = first; number <= last; number++) ?_frames[number]],
    ];
    final frames = byMove.flattenedToList;
    // One thread builds a frame while the other paints the last one: it is late
    // when either of them does not fit in its turn.
    final inTime = frames.where(
      (it) => it.buildDuration <= _budget && it.rasterDuration <= _budget,
    );
    final turns = byMove.map(_turnsOf).sum;
    return [
      '${frames.length} frames',
      'up to 16 ms: ${_share(inTime.length, frames.length)}',
      'turns of the screen with a new one: ${_share(frames.length, turns)}',
      'build: ${_spread(frames.map((it) => it.buildDuration))}',
      'raster: ${_spread(frames.map((it) => it.rasterDuration))}',
    ].join(' | ');
  }

  /// How many times the screen was ready for a frame, from the first to the
  /// last one.
  int _turnsOf(List<FrameTiming> move) {
    if (move.isEmpty) return 0;
    int startOf(FrameTiming frame) =>
        frame.timestampInMicroseconds(FramePhase.vsyncStart);
    final spent = startOf(move.last) - startOf(move.first);
    return (spent * pace / Duration.microsecondsPerSecond).round() + 1;
  }

  String _share(int some, int all) =>
      '${(some / all * 100).toStringAsFixed(1)}%';

  String _spread(Iterable<Duration> times) {
    final inOrder = times.toList()..sort();
    String at(double share) {
      final time = inOrder[((inOrder.length - 1) * share).round()];
      return (time.inMicroseconds / 1000).toStringAsFixed(1);
    }

    return 'p50 ${at(0.5)}, p95 ${at(0.95)}, p99 ${at(0.99)}, '
        'worst ${at(1)} ms';
  }
}
