import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_view.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/features/seats/view_models/seats_state.dart';
import 'package:soldout/ui/features/seats/views/blank_seats.dart';
import 'package:soldout/ui/features/seats/views/seat_camera.dart';
import 'package:soldout/ui/features/seats/views/seat_list.dart';
import 'package:soldout/ui/features/seats/views/sector_chips.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing.dart';
import 'package:soldout/ui/features/seats/views/sector_panel.dart';

/// The sectors and the seats of the open one, on a map or in a list.
class const SeatsPage({
  required final SeatsState state,

  /// Null while nobody knows how the person likes to choose.
  required final SeatView? view,

  /// Null while the seats do not come.
  required final SectorDrawing? drawing,
  required final SeatCamera camera,
  required final ValueChanged<String> onOpenSector,
  required final ValueChanged<Seat> onTouch,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      if (state.event case final event?)
        PageMargins(
          builder: (_, margins) => SectorChips(
            sectors: event.sectors,
            openId: state.sector?.id,
            margins: margins,
            onOpen: onOpenSector,
          ),
        ),
      Expanded(
        child: switch ((view, drawing)) {
          (.map, final drawing?) => SafeArea(
            top: false,
            bottom: false,
            child: SectorPanel(
              drawing: drawing,
              camera: camera,
              onTouch: onTouch,
            ),
          ),
          (.list, final drawing?) => SeatList(
            key: ValueKey(drawing.sector.sectorId),
            seats: drawing.sector,
            price: state.sector?.price,
            situationOf: state.situationOf,
            onTouch: onTouch,
          ),
          _ => BlankSeats(view: view),
        },
      ),
    ],
  );
}
