import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/features/seats/views/seat_camera.dart';
import 'package:soldout/ui/features/seats/views/seat_stamps.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing.dart';
import 'package:soldout/ui/features/seats/views/sector_painter.dart';
import 'package:soldout/ui/features/seats/views/text_stamps.dart';

/// A sector under the fingers. One of them drags it, two bring it closer, and a
/// touch picks a seat, but only when the seats have the size of a finger: from
/// farther away it comes closer.
class const SectorMap({
  required final SectorDrawing drawing,
  required final SeatCamera camera,
  required final ValueChanged<Seat> onTouch,
  super.key,
}) extends StatefulWidget {
  @override
  State<SectorMap> createState() => _SectorMapState();
}

class _SectorMapState extends State<SectorMap> {
  /// The finger came to stop what was moving, not to pick what was passing.
  var _isCatching = false;
  final _stamps = SeatStamps();

  SeatCamera get _camera => widget.camera;

  @override
  void dispose() {
    _stamps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label:
        'Mapa dos assentos. Com o leitor de tela, use o botão “Ver em '
        'lista”.',
    child: Listener(
      onPointerDown: (_) => _isCatching = _camera.hold(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp: _onTap,
        onScaleStart: (touch) => _camera.grab(touch.localFocalPoint),
        onScaleUpdate: (touch) =>
            _camera.drag(touch.localFocalPoint, zoom: touch.scale),
        onScaleEnd: _onScaleEnd,
        child: TextStampsBuilder(
          style: AppText.supportOf(context).strong
              .copyWith(color: AppColors.ink),
          builder: (_, numbers) => LayoutBuilder(
            builder: (_, room) => _sector(room.biggest, numbers),
          ),
        ),
      ),
    ),
  );

  Widget _sector(Size window, TextStamps numbers) {
    final drawing = widget.drawing;
    _camera.look(
      drawing.sector.sectorId,
      window: window,
      sector: drawing.size,
      start: () => drawing.start,
    );
    return RepaintBoundary(
      child: CustomPaint(
        size: window,
        painter: SectorPainter(
          drawing: drawing,
          camera: _camera,
          stamps: _stamps,
          numbers: numbers,
          pixelRatio: MediaQuery.devicePixelRatioOf(context),
        ),
      ),
    );
  }

  void _onTap(TapUpDetails touch) {
    if (_isCatching) return;
    final finger = touch.localPosition;
    if (!_camera.isAtFingerSize) {
      return _camera.comeCloseTo(
        finger,
        isInstant: MediaQuery.disableAnimationsOf(context),
      );
    }
    final seat = widget.drawing.seatUnder(_camera.pointUnder(finger));
    if (seat != null) widget.onTouch(seat);
  }

  /// With a finger still down, it is the other one that goes on.
  void _onScaleEnd(ScaleEndDetails touch) {
    if (touch.pointerCount == 0) _camera.fling(touch.velocity);
  }
}
