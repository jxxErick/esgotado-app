import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/features/seats/view_models/seats_state.dart';
import 'package:soldout/ui/features/seats/views/seat_camera.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing.dart';

/// Keeps the drawing of the open sector, and the camera that looks at it: the
/// map and the miniature share the two, each at its end of the screen.
class const SectorDrawingBuilder({
  required final SeatsState state,

  /// While the seats do not come there is nothing to draw.
  required final Widget Function(
    BuildContext context,
    SectorDrawing? drawing,
    SeatCamera camera,
  )
  builder,
  super.key,
}) extends StatefulWidget {
  @override
  State<SectorDrawingBuilder> createState() => _SectorDrawingBuilderState();
}

class _SectorDrawingBuilderState extends State<SectorDrawingBuilder>
    with SingleTickerProviderStateMixin {
  late final SeatCamera _camera;
  SectorDrawing? _drawing;

  /// The seats of the person in the last [_drawing].
  List<NamedSeat>? _mine;

  @override
  void initState() {
    super.initState();
    _camera = SeatCamera(vsync: this);
  }

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  /// The screen changes for many reasons, and few of them move a seat.
  SectorDrawing? _drawingOn(TargetPlatform platform) {
    final state = widget.state;
    final sector = state.sectorSeats;
    if (sector == null) return null;
    final pitch = AppSizes.fingerOn(platform);
    final last = _drawing;
    if (last != null &&
        last.pitch == pitch &&
        identical(last.sector, sector) &&
        identical(_mine, state.mine)) {
      return last;
    }
    _mine = state.mine;
    return _drawing = SectorDrawing(
      sector: sector,
      pitch: pitch,
      situationOf: state.situationOf,
    );
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _drawingOn(Theme.of(context).platform), _camera);
}
