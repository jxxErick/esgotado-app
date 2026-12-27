import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/features/seats/views/seat_camera.dart';

const _window = Size(300, 400);

/// Forty rows of twenty seats.
const _sector = Size(960, 1920);

void main() {
  late SeatCamera camera;

  setUp(() => camera = SeatCamera(vsync: const TestVSync()));
  tearDown(() => camera.dispose());

  void look({
    String at = 'stalls',
    Size window = _window,
    Size sector = _sector,
    Offset start = const Offset(480, 960),
  }) => camera.look(at, window: window, sector: sector, start: () => start);

  group('opening', () {
    test('has the start in the middle, at the size of a finger', () {
      look();

      expect(camera.scale, 1);
      expect(camera.isAtFingerSize, isTrue);
      expect(camera.view.center, const Offset(480, 960));
      expect(camera.view.size, _window);
    });

    test('shows nothing but the sector', () {
      look(start: .zero);
      expect(camera.view.topLeft, Offset.zero);

      look(at: 'box', start: const Offset(960, 1920));
      expect(camera.view.bottomRight, const Offset(960, 1920));
    });

    test('of a small sector, is under the stage and in the middle', () {
      look(sector: const Size(200, 100), start: const Offset(24, 24));

      expect(camera.scale, 1);
      expect(camera.origin, const Offset(-50, 0));
    });

    test('happens only once for each sector', () {
      look();
      look(start: .zero);
      expect(camera.view.center, const Offset(480, 960));

      look(at: 'box', start: .zero);
      expect(camera.origin, Offset.zero);
    });

    test('happens again when the map comes back', () {
      look(start: .zero);
      camera.forget();
      look();

      expect(camera.view.center, const Offset(480, 960));
    });

    test('waits for there to be some room', () {
      look(window: .zero);
      expect(camera.origin, Offset.zero);

      look();
      expect(camera.view.center, const Offset(480, 960));
    });
  });

  test('stays at the same place when the window changes', () {
    look();
    final corner = camera.origin;

    look(window: const Size(300, 340));
    expect(camera.origin, corner);

    // Not at the price of showing what is not the sector.
    look(window: const Size(700, 1400));
    expect(camera.view.bottomRight, const Offset(960, 1920));
  });

  group('one finger', () {
    test('takes the sector along', () {
      look();
      final before = camera.pointUnder(const Offset(100, 100));

      camera
        ..grab(const Offset(100, 100))
        ..drag(const Offset(40, 130), zoom: 1);

      expect(camera.pointUnder(const Offset(40, 130)), before);
    });

    test('at the edge goes alone, and comes back with no delay', () {
      look(start: .zero);

      camera
        ..grab(const Offset(100, 100))
        ..drag(const Offset(200, 300), zoom: 1);
      expect(camera.origin, Offset.zero);

      camera.drag(const Offset(190, 280), zoom: 1);
      expect(camera.origin, const Offset(10, 20));
    });
  });

  group('two fingers', () {
    test('bring closer what is between them', () {
      look();
      final before = camera.pointUnder(const Offset(200, 150));

      camera
        ..grab(const Offset(200, 150))
        ..drag(const Offset(210, 160), zoom: 1.5);

      expect(camera.scale, 1.5);
      expect(
        camera.pointUnder(const Offset(210, 160)),
        offsetMoreOrLessEquals(before),
      );
    });

    test('go from the whole sector to twice a finger', () {
      look();

      camera
        ..grab(const Offset(150, 200))
        ..drag(const Offset(150, 200), zoom: 9);
      expect(camera.scale, SeatCamera.closest);

      camera
        ..grab(const Offset(150, 200))
        ..drag(const Offset(150, 200), zoom: 0.01);
      expect(camera.scale, _window.height / _sector.height);
      expect(camera.view.top, 0);
      expect(camera.view.bottom, 1920);
      expect(camera.view.center.dx, moreOrLessEquals(480));
      expect(camera.isAtFingerSize, isFalse);
    });

    test('do not make a small sector smaller than a finger', () {
      look(sector: const Size(200, 100));

      camera
        ..grab(const Offset(150, 50))
        ..drag(const Offset(150, 50), zoom: 0.2);

      expect(camera.scale, 1);
    });
  });

  group('thrown', () {
    const up = Velocity(pixelsPerSecond: Offset(0, -1000));

    Future<void> pass(WidgetTester tester, int milliseconds) async {
      for (var gone = 0; gone < milliseconds; gone += 16) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    testWidgets('goes on, slower and slower, until it stops', (tester) async {
      look(start: .zero);

      camera.fling(up);
      await tester.pump();
      expect(camera.isMoving, isTrue);
      await pass(tester, 200);
      final first = camera.origin.dy;
      await pass(tester, 200);
      final second = camera.origin.dy - first;
      await pass(tester, 2000);

      expect(first, greaterThan(second));
      expect(second, greaterThan(0));
      expect(camera.isMoving, isFalse);
    });

    testWidgets('stops under the finger, that came for it', (tester) async {
      look(start: .zero);
      camera.fling(up);
      await tester.pump();
      await pass(tester, 100);

      expect(camera.hold(), isTrue);
      final there = camera.origin;
      await pass(tester, 100);

      expect(camera.origin, there);
      expect(camera.hold(), isFalse);
    });

    testWidgets('has nowhere to go from the edge', (tester) async {
      look(start: const Offset(480, 1700));
      camera.fling(up);
      await tester.pump();
      await pass(tester, 300);

      // A touch is for a seat again as soon as it looks still.
      expect(camera.view.bottom, 1920);
      expect(camera.isMoving, isFalse);
    });

    testWidgets('without strength, stays', (tester) async {
      look();

      camera.fling(const Velocity(pixelsPerSecond: Offset(20, 10)));

      expect(camera.isMoving, isFalse);
    });
  });

  group('asked to go somewhere', () {
    const finger = Offset(90, 310);

    void goFar() => camera
      ..grab(const Offset(150, 200))
      ..drag(const Offset(150, 200), zoom: 0.01);

    testWidgets('comes close to the finger, all the way', (tester) async {
      look();
      goFar();
      final touched = camera.pointUnder(finger);

      camera.comeCloseTo(finger, isInstant: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(camera.scale, inExclusiveRange(0.3, 1));
      // To the sides the sector is still too small to go where it should.
      expect(camera.pointUnder(finger).dy, moreOrLessEquals(touched.dy));
      await tester.pump(const Duration(milliseconds: 200));

      expect(camera.isAtFingerSize, isTrue);
      expect(
        camera.pointUnder(finger),
        offsetMoreOrLessEquals(touched, epsilon: 0.01),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(camera.isMoving, isFalse);
    });

    testWidgets('gets there even if a finger comes down', (tester) async {
      look(start: .zero);

      camera.show(const Offset(480, 960), isInstant: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(camera.hold(), isTrue);
      await tester.pumpAndSettle();

      expect(
        camera.view.center,
        offsetMoreOrLessEquals(const Offset(480, 960), epsilon: 0.01),
      );
    });

    testWidgets('but a drag is the last word', (tester) async {
      look(start: .zero);
      camera.show(const Offset(480, 960), isInstant: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      camera.grab(const Offset(100, 100));
      final there = camera.origin;
      await tester.pump(const Duration(milliseconds: 100));

      expect(camera.origin, there);
    });

    test('goes at once for who asked for less movement', () {
      look();
      goFar();
      final touched = camera.pointUnder(finger);

      camera.comeCloseTo(finger, isInstant: true);

      expect(camera.isMoving, isFalse);
      expect(camera.scale, 1);
      expect(camera.pointUnder(finger), offsetMoreOrLessEquals(touched));
    });
  });

  test('tells only of what is seen', () {
    var times = 0;
    look();
    camera.addListener(() => times++);

    look();
    expect(times, 0);

    camera
      ..grab(const Offset(10, 10))
      ..drag(const Offset(20, 20), zoom: 1);
    expect(times, 1);
  });
}
