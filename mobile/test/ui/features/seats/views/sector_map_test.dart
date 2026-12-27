import 'dart:ui' as ui;

import 'package:alchemist/alchemist.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/features/seats/views/row_letters.dart';
import 'package:soldout/ui/features/seats/views/seat_camera.dart';
import 'package:soldout/ui/features/seats/views/seat_legend.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing.dart';
import 'package:soldout/ui/features/seats/views/sector_map.dart';
import 'package:soldout/ui/features/seats/views/sector_miniature.dart';
import 'package:soldout/ui/features/seats/views/stage_strip.dart';

import '../../../../fakes/some_seats.dart';
import '../../../for_everyone.dart';
import '../../../on_both_phones.dart';

Future<void> main() async {
  final sector = wideSector(
    'stalls',
    statuses: {'A3': .held, 'A4': .sold, 'B5': .held, 'C1': .sold},
  );

  await goldenTest(
    'the map of a sector',
    fileName: 'sector_map',
    builder: () => onBothPhones({
      'at the size of a finger': _MapPage(sector: sector, mine: .chosen),
      'with the seats kept': _MapPage(sector: sector, mine: .kept),
      'closer': _MapPage(sector: sector, zoom: 2),
      'half of a finger': _MapPage(sector: sector, zoom: 0.5),
      'from afar': _MapPage(
        sector: wideSector('stalls', rows: 50, seatsPerRow: 100),
        zoom: 0.01,
      ),
      'a small sector': _MapPage(
        sector: wideSector('box', rows: 2, seatsPerRow: 3),
      ),
      'rows after Z': _MapPage(
        sector: wideSector('stalls', rows: 30),
        lookingAt: const Offset(0, 9999),
      ),
    }, height: 330),
  );

  late SeatCamera camera;
  late List<Seat> touched;

  Future<void> open(
    WidgetTester tester, {
    double zoom = 1,
    bool isCalm = false,
  }) async {
    touched = [];
    await pumpScreen(
      tester,
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: isCalm),
          child: _MapPage(
            sector: wideSector('stalls', rows: 50, seatsPerRow: 100),
            zoom: zoom,
            onTouch: touched.add,
            onReady: (it) => camera = it,
          ),
        ),
      ),
    );
  }

  final map = find.byType(SectorMap);

  /// Where a seat of the row B is on the screen.
  Offset placeOf(WidgetTester tester, int number) =>
      tester.getTopLeft(map) +
      (Offset((number - 0.5) * 48, 1.5 * 48) - camera.origin) * camera.scale;

  testWidgets('a touch is for the seat under it', (tester) async {
    await open(tester);

    await tester.tapAt(placeOf(tester, 50));
    await tester.tapAt(placeOf(tester, 51));

    expect(touched.map((it) => it.id), ['stalls-B50', 'stalls-B51']);
  });

  testWidgets('from afar a touch only comes closer, to where it was', (
    tester,
  ) async {
    await open(tester, zoom: 0.4);
    final finger = placeOf(tester, 48);

    await tester.tapAt(finger);
    await tester.pumpAndSettle();
    expect(touched, isEmpty);
    expect(camera.scale, 1);

    await tester.tapAt(finger);
    expect(touched.single.id, 'stalls-B48');
  });

  testWidgets('with less movement, it comes closer at once', (tester) async {
    await open(tester, zoom: 0.4, isCalm: true);

    await tester.tapAt(placeOf(tester, 48));

    expect(camera.scale, 1);
    expect(camera.isMoving, isFalse);
  });

  testWidgets('a finger takes the map along, and throws it', (tester) async {
    await open(tester);
    final before = camera.origin;

    await tester.fling(map, const Offset(-200, 0), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(camera.origin.dx, greaterThan(before.dx + 200));
    expect(camera.isMoving, isTrue);

    // This one came to stop it, not to pick what was passing.
    await tester.tapAt(tester.getCenter(map));
    expect(touched, isEmpty);
    expect(camera.isMoving, isFalse);

    await tester.tapAt(tester.getCenter(map));
    expect(touched, hasLength(1));
  });

  testWidgets('two fingers bring it closer, and pick nothing', (tester) async {
    await open(tester);
    final center = tester.getCenter(map);
    final left = await tester.startGesture(center - const Offset(40, 0));
    final right = await tester.startGesture(center + const Offset(40, 0));

    for (var step = 0; step < 10; step++) {
      await left.moveBy(const Offset(-6, 0));
      await right.moveBy(const Offset(6, 0));
      await tester.pump();
    }
    await left.up();
    await right.up();
    await tester.pumpAndSettle();

    expect(camera.scale, inExclusiveRange(1.5, SeatCamera.closest + 0.01));
    expect(touched, isEmpty);
  });

  /// Brings the map to [zoom], little by little.
  Future<void> pinch(WidgetTester tester, {required double zoom}) async {
    const steps = 20;
    final from = camera.scale;
    camera.grab(.zero);
    for (var step = 1; step <= steps; step++) {
      camera.drag(.zero, zoom: 1 + (zoom / from - 1) * step / steps);
      await tester.pump();
    }
    expect(camera.scale, moreOrLessEquals(zoom));
  }

  testWidgets('from afar, all the seats are one single call', (tester) async {
    await open(tester);
    expect(map, paintsExactlyCountTimes(#drawRawAtlas, 1));

    await pinch(tester, zoom: 0.3);
    expect(map, paintsExactlyCountTimes(#drawRawAtlas, 1));
    expect(map, paintsExactlyCountTimes(#drawRRect, 0));

    // Too small to have a mark.
    await pinch(tester, zoom: 0.1);
    expect(map, paintsExactlyCountTimes(#drawRawAtlas, 0));
    expect(map, paintsExactlyCountTimes(#drawRawPoints, 1));
  });

  testWidgets('the stamps are made once, and leave with the map', (
    tester,
  ) async {
    var made = 0;
    final alive = <Object>{};
    void listen(ObjectEvent event) {
      if (event.object is! ui.Image) return;
      if (event is ObjectCreated) {
        made++;
        alive.add(event.object);
      } else {
        alive.remove(event.object);
      }
    }

    FlutterMemoryAllocations.instance.addListener(listen);
    addTearDown(() => FlutterMemoryAllocations.instance.removeListener(listen));
    await open(tester);
    expect(made, 1);

    // In the middle of a pinch there would be no time for another sheet.
    await pinch(tester, zoom: 0.1);
    await pinch(tester, zoom: 2);
    await pinch(tester, zoom: 1);
    expect(made, 1);
    expect(alive, hasLength(1));

    await tester.pumpWidget(const SizedBox());
    expect(alive, isEmpty);
  });

  testWidgets('the miniature takes the map to where it is touched', (
    tester,
  ) async {
    await open(tester);
    final miniature = tester.getRect(find.byType(SectorMiniature));

    // The seats are 100 × 50, so they fill its width and are in the middle.
    await tester.tapAt(miniature.centerRight - const Offset(2, 0));
    await tester.pumpAndSettle();
    expect(camera.view.right, 4800);
    expect(camera.view.center.dy, moreOrLessEquals(1200, epsilon: 20));

    await tester.tapAt(miniature.center);
    await tester.pumpAndSettle();
    expect(camera.view.center.dx, moreOrLessEquals(2400, epsilon: 20));
  });

  testWidgets('says what it is to who cannot see it', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);

    expect(
      find.bySemanticsLabel(RegExp('Mapa dos assentos.*Ver em lista')),
      findsOne,
    );
    // Five thousand buttons would be of no help.
    expect(find.bySemanticsLabel(RegExp('assento 1|B50')), findsNothing);
    semantics.dispose();
  });
}

/// The pieces of the map around each other, as on the screen.
class const _MapPage({
  required final SectorSeats sector,

  /// What C7 and C8 are, for the camera to start there.
  final SeatSituation mine = .free,
  final double zoom = 1,
  final Offset? lookingAt,
  final ValueChanged<Seat>? onTouch,
  final ValueChanged<SeatCamera>? onReady,
}) extends StatefulWidget {
  @override
  State<_MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<_MapPage>
    with SingleTickerProviderStateMixin {
  late final SeatCamera _camera;

  @override
  void initState() {
    super.initState();
    _camera = SeatCamera(vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      const middle = Offset(100, 60);
      if (widget.lookingAt case final point?) {
        _camera.show(point, isInstant: true);
      }
      _camera
        ..grab(middle)
        ..drag(middle, zoom: widget.zoom);
      widget.onReady?.call(_camera);
    });
  }

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final drawing = SectorDrawing(
      sector: widget.sector,
      pitch: AppSizes.fingerOn(Theme.of(context).platform),
      situationOf: (seat) => switch (seat) {
        Seat(row: 'C', number: 7 || 8) => widget.mine,
        Seat(status: .available) => .free,
        Seat(status: .held) => .held,
        _ => .sold,
      },
    );
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        const StageStrip(),
        Expanded(
          child: Row(
            crossAxisAlignment: .stretch,
            children: [
              RowLetters(drawing: drawing, camera: _camera),
              Expanded(
                child: SectorMap(
                  drawing: drawing,
                  camera: _camera,
                  onTouch: widget.onTouch ?? (_) {},
                ),
              ),
            ],
          ),
        ),
        SeatLegend(hasHold: widget.mine == .kept),
        Align(
          alignment: .centerLeft,
          child: SectorMiniature(drawing: drawing, camera: _camera),
        ),
      ],
    );
  }
}
