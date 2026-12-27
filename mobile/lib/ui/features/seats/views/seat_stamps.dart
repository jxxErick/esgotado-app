import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/ui/features/seats/views/seat_ink.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing.dart';

/// Draws seats by the thousand. All that a seat can be is drawn one time on a
/// sheet, in every size, and from there it is stamped in one single call. One
/// by one, the seats of a map from afar do not fit in the time of a frame
/// (docs/mobile/03-architecture.md, 8).
///
/// The sheet is made once, and not at each new size: that would be in the
/// middle of a pinch, when there is no time to spare.
class SeatStamps() {
  /// From the size of a finger down, each one a bit smaller than the last. A
  /// stamp only gets smaller than it was drawn, and so little that nobody sees.
  static final List<double> _sizes = [
    for (var step = 0; step < 7; step++) pow(_nextSize, step).toDouble(),
  ];
  static final double _nextSize = pow(2, -1 / 4).toDouble();

  /// Clear pixels around each drawing, for no color to get into the next one.
  static const _room = 2;

  static final _smooth = Paint()..filterQuality = .low;

  _Sheet? _sheet;

  /// Draws [seats] on a canvas that is already at the [scale] of the camera.
  void draw(
    Canvas canvas,
    List<DrawnSeat> seats, {
    required double side,
    required double scale,
    required double pixelRatio,
  }) {
    if (scale > 1) {
      // From this close they are few, and none of the stamps is so large.
      final ink = SeatInk(side: side, line: _lineAt(scale));
      for (final (seat: _, :situation, :center) in seats) {
        ink.draw(canvas, center, situation);
      }
      return;
    }
    final (key: _, :image, :rows) = _sheetFor((
      side: side,
      pixelRatio: pixelRatio,
    ));
    final (size: _, :top, :cell, :density) = rows.lastWhere(
      (it) => it.size >= scale,
    );
    final places = Float32List(seats.length * 4);
    final cells = Float32List(seats.length * 4);
    final toCorner = cell / density / 2;
    for (final (index, (seat: _, :situation, :center)) in seats.indexed) {
      final at = index * 4;
      // How much the stamp shrinks and turns, and where its corner goes.
      places[at] = 1 / density;
      places[at + 2] = center.dx - toCorner;
      places[at + 3] = center.dy - toCorner;
      cells[at] = situation.index * cell;
      cells[at + 1] = top;
      cells[at + 2] = (situation.index + 1) * cell;
      cells[at + 3] = top + cell;
    }
    canvas.drawRawAtlas(image, places, cells, null, null, null, _smooth);
  }

  void dispose() {
    _sheet?.image.dispose();
    _sheet = null;
  }

  /// The outline of the free seat. From afar it has to be wider, or it is lost.
  static double _lineAt(double scale) => max(2, 1.5 / scale);

  _Sheet _sheetFor(_SheetKey key) {
    if (_sheet case final sheet? when sheet.key == key) return sheet;
    dispose();
    return _sheet = _draw(key);
  }

  /// A size in each row, and in each column something that a seat can be.
  static _Sheet _draw(_SheetKey key) {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final rows = <_Row>[];
    var top = 0.0;
    for (final size in _sizes) {
      final density = size * key.pixelRatio;
      final cell = (key.side * density).ceilToDouble() + 2 * _room;
      final ink = SeatInk(side: key.side, line: _lineAt(size * _nextSize));
      canvas
        ..save()
        ..translate(0, top)
        ..scale(density);
      for (final situation in SeatSituation.values) {
        final center = Offset(situation.index + 0.5, 0.5) * (cell / density);
        ink.draw(canvas, center, situation);
      }
      canvas.restore();
      rows.add((size: size, top: top, cell: cell, density: density));
      top += cell;
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      (rows.first.cell * SeatSituation.values.length).toInt(),
      top.toInt(),
    );
    picture.dispose();
    return (key: key, image: image, rows: rows);
  }
}

typedef _SheetKey = ({double side, double pixelRatio});

typedef _Sheet = ({_SheetKey key, Image image, List<_Row> rows});

/// All in pixels of the sheet: its density is how many of them there are for
/// each unit of the sector.
typedef _Row = ({double size, double top, double cell, double density});
