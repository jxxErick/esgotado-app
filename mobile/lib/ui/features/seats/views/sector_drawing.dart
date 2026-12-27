import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';

typedef DrawnSeat = ({Seat seat, SeatSituation situation, Offset center});

/// A sector ready to be drawn: where each seat is, and what it is to the
/// person.
///
/// It is a grid, so the seat under a finger comes out of a division. All of it
/// is measured with the seats at the size of a finger.
class SectorDrawing._({
  required final SectorSeats sector,

  /// From a seat to the next one: the size of a finger, room included.
  required final double pitch,
  required final int columns,
  required final List<List<SeatSituation>> _situations,

  /// The center of every seat, by what it is, in the way a canvas wants them.
  required final Map<SeatSituation, Float32List> dots,
}) {
  factory({
    required SectorSeats sector,
    required double pitch,
    required SeatSituation Function(Seat seat) situationOf,
  }) {
    final situations = [
      for (final row in sector.rows)
        [for (final seat in row.seats) situationOf(seat)],
    ];
    return SectorDrawing._(
      sector: sector,
      pitch: pitch,
      columns: situations.fold(0, (most, row) => max(most, row.length)),
      situations: situations,
      dots: _dotsOf(situations, pitch),
    );
  }

  static const double _room = AppSpacing.sm;

  int get rows => sector.rows.length;

  double get side => pitch - _room;

  Size get size => Size(columns * pitch, rows * pitch);

  Offset centerOf(int row, int column) => _centerOf(row, column, pitch);

  static Offset _centerOf(int row, int column, double pitch) =>
      Offset((column + 0.5) * pitch, (row + 0.5) * pitch);

  /// Null where the row is shorter than the others.
  DrawnSeat? _at(int row, int column) {
    if (row < 0 || row >= rows || column < 0) return null;
    final seats = sector.rows[row].seats;
    if (column >= seats.length) return null;
    return (
      seat: seats[column],
      situation: _situations[row][column],
      center: centerOf(row, column),
    );
  }

  /// The one under a finger. The room around a seat is also its own.
  Seat? seatUnder(Offset point) =>
      _at((point.dy / pitch).floor(), (point.dx / pitch).floor())?.seat;

  /// All that a piece of the sector shows, even if only by the edge.
  List<DrawnSeat> seatsIn(Rect piece) {
    final Rect(:left, :top, :right, :bottom) = piece;
    final lastRow = min(rows, (bottom / pitch).ceil());
    final lastColumn = min(columns, (right / pitch).ceil());
    return [
      for (var row = max(0, top ~/ pitch); row < lastRow; row++)
        for (var column = max(0, left ~/ pitch); column < lastColumn; column++)
          ?_at(row, column),
    ];
  }

  static Map<SeatSituation, Float32List> _dotsOf(
    List<List<SeatSituation>> situations,
    double pitch,
  ) {
    final centers = <SeatSituation, List<double>>{};
    for (final (row, seats) in situations.indexed) {
      for (final (column, situation) in seats.indexed) {
        final Offset(:dx, :dy) = _centerOf(row, column, pitch);
        (centers[situation] ??= [])
          ..add(dx)
          ..add(dy);
      }
    }
    return centers.map((it, all) => MapEntry(it, Float32List.fromList(all)));
  }

  /// Where the map opens: at the seats of the person or, without any here, at
  /// the free one closest to the stage and to the middle.
  Offset get start {
    final mine = _where((it) => it == .chosen || it == .kept);
    if (mine.isNotEmpty) {
      return mine.fold(Offset.zero, (sum, it) => sum + it) /
          mine.length.toDouble();
    }
    final middle = size.width / 2;
    double toTheMiddle(Offset seat) => (seat.dx - middle).abs();
    for (var row = 0; row < rows; row++) {
      final free = _where((it) => it == .free, row: row);
      if (free.isEmpty) continue;
      return free.reduce((a, b) => toTheMiddle(b) < toTheMiddle(a) ? b : a);
    }
    return Offset(middle, 0);
  }

  List<Offset> _where(bool Function(SeatSituation) test, {int? row}) => [
    for (final (index, situations) in _situations.indexed)
      if (row == null || row == index)
        for (final (column, situation) in situations.indexed)
          if (test(situation)) centerOf(index, column),
  ];
}
