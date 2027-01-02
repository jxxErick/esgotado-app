import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';
import 'package:soldout/ui/features/seats/views/seat_row_tile.dart';

/// The seats of a sector with no map: for who listens to the screen, and for
/// who would rather read. It arrives with one row open: the one of the seats of
/// the person or, without any, the first with room.
class const SeatList({
  required final SectorSeats seats,
  required final Money? price,
  required final SeatSituation Function(Seat seat) situationOf,
  required final ValueChanged<Seat> onTouch,
  super.key,
}) extends StatefulWidget {
  @override
  State<SeatList> createState() => _SeatListState();
}

class _SeatListState extends State<SeatList> {
  /// Where the list opens: with the row before the open one still in sight, for
  /// nobody to take the open one for the first.
  final GlobalKey _top = GlobalKey();
  late final int _open;

  @override
  void initState() {
    super.initState();
    final mine = _firstRowWith((it) => it == .chosen || it == .kept);
    _open = mine >= 0 ? mine : _firstRowWith((it) => it == .free);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_top.currentContext case final row?) Scrollable.ensureVisible(row);
    });
  }

  int _firstRowWith(bool Function(SeatSituation) test) =>
      widget.seats.rows.indexWhere(
        (row) => row.seats.any((seat) => test(widget.situationOf(seat))),
      );

  @override
  Widget build(BuildContext context) => PageMargins(
    builder: (context, margins) => SingleChildScrollView(
      padding: margins.copyWith(
        bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
      ),
      child: RuledList(
        children: [
          for (final (index, row) in widget.seats.rows.indexed)
            SeatRowTile(
              key: index == _open - 1 ? _top : ValueKey(row.label),
              row: row,
              price: widget.price,
              situationOf: widget.situationOf,
              onTouch: widget.onTouch,
              startsOpen: index == _open,
            ),
        ],
      ),
    ),
  );
}
