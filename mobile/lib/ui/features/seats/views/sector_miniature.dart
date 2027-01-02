import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/features/seats/views/seat_camera.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing.dart';
import 'package:soldout/ui/features/seats/views/sector_painter.dart';

/// The whole sector in a corner of the screen, with a frame around the piece
/// that the map is showing. A touch takes the map there.
class const SectorMiniature({
  /// Null while the seats do not come.
  required final SectorDrawing? drawing,
  required final SeatCamera camera,

  /// It takes the whole width of a column, and not a corner below the map.
  final bool isInColumn = false,
  super.key,
}) extends StatelessWidget {
  /// The same room for every sector: the rest of the screen stays still when
  /// another one opens.
  static const _corner = Size(120, 88);
  static const _inColumn = Size(.infinity, 120);

  /// A sector with few seats would be as large here as on the map.
  static const _largest = 0.25;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.fromSize(
      size: isInColumn ? _inColumn : _corner,
      child: switch (drawing) {
        final drawing? => LayoutBuilder(
          builder: (context, room) => Align(
            alignment: isInColumn ? .topLeft : .centerLeft,
            child: _sector(context, drawing, room.biggest),
          ),
        ),
        null => const ColoredBox(color: AppColors.sand),
      },
    ),
  );

  Widget _sector(BuildContext context, SectorDrawing drawing, Size room) {
    final Size(:width, :height) = drawing.size;
    final scale = min(_largest, min(room.width / width, room.height / height));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (touch) => camera.show(
        touch.localPosition / scale,
        isInstant: MediaQuery.disableAnimationsOf(context),
      ),
      child: CustomPaint(
        foregroundPainter: _FramePainter(camera: camera, scale: scale),
        // The seats are drawn again only when one of them changes, and not at
        // each step of the frame.
        child: RepaintBoundary(
          child: CustomPaint(
            size: drawing.size * scale,
            painter: _SeatsPainter(drawing: drawing, scale: scale),
          ),
        ),
      ),
    );
  }
}

class const _SeatsPainter({
  required final SectorDrawing _drawing,
  required final double _scale,
}) extends CustomPainter {
  /// Closer to each other than this, the seats are one single thing.
  static const _leastRoom = 0.5;

  @override
  void paint(Canvas canvas, Size size) {
    final SectorDrawing(:side, :pitch) = _drawing;
    final hasRoom = (pitch - side) * _scale >= _leastRoom;
    canvas.scale(_scale);
    SectorPainter.paintDots(canvas, _drawing, side: hasRoom ? side : pitch);
  }

  @override
  bool shouldRepaint(_SeatsPainter old) => old._drawing != _drawing;
}

class _FramePainter({
  required final SeatCamera _camera,
  required final double _scale,
}) extends CustomPainter {
  this : super(repaint: _camera);

  final Paint _line = AppLines.ink.toPaint()..style = .stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect(:topLeft, :bottomRight) = _camera.view;
    final frame = Rect.fromPoints(
      topLeft * _scale,
      bottomRight * _scale,
    ).intersect(Offset.zero & size);
    // Around the seats, not over them.
    if (!frame.isEmpty) canvas.drawRect(frame.inflate(1), _line);
  }

  @override
  bool shouldRepaint(_FramePainter old) => old._scale != _scale;
}
