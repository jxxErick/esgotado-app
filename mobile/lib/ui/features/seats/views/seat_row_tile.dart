import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/features/seats/views/seat_number.dart';

/// A row of seats: how many are left and, when it is open, which ones.
class const SeatRowTile({
  required final SeatRow row,
  required final Money? price,
  required final SeatSituation Function(Seat seat) situationOf,
  required final ValueChanged<Seat> onTouch,
  required final bool startsOpen,
  super.key,
}) extends StatefulWidget {
  @override
  State<SeatRowTile> createState() => _SeatRowTileState();
}

class _SeatRowTileState extends State<SeatRowTile> {
  /// The seats that were worth showing when the row opened. One that somebody
  /// takes after that stays, crossed out, or the next one would move to under
  /// the finger. Null while the row is closed.
  Set<String>? _shown;

  @override
  void initState() {
    super.initState();
    if (widget.startsOpen) _shown = _worthShowing;
  }

  Set<String> get _worthShowing => {
    for (final seat in widget.row.seats)
      if (widget.situationOf(seat) == .free || _isMine(seat)) seat.id,
  };

  bool _isMine(Seat seat) => switch (widget.situationOf(seat)) {
    .chosen || .kept => true,
    .free || .held || .sold => false,
  };

  void _toggle() =>
      setState(() => _shown = _shown == null ? _worthShowing : null);

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final canOpen = shown != null || _worthShowing.isNotEmpty;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            expanded: canOpen ? shown != null : null,
            child: ListRow(
              label: 'Fileira ${widget.row.label}',
              value: switch (widget.row.available) {
                0 => 'nenhum livre',
                1 => '1 livre',
                final count => '$count livres',
              },
              icon: switch (shown) {
                _ when !canOpen => null,
                null => .options,
                _ => .fold,
              },
              keepsIconPlace: true,
              onTap: canOpen ? _toggle : null,
            ),
          ),
        ),
        if (shown != null)
          Padding(
            padding: const .only(bottom: AppSpacing.lg),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final seat in widget.row.seats)
                  if (shown.contains(seat.id) || _isMine(seat)) _number(seat),
              ],
            ),
          ),
      ],
    );
  }

  Widget _number(Seat seat) => SeatNumber(
    key: ValueKey(seat.id),
    number: seat.number,
    situation: widget.situationOf(seat),
    label: [
      'Fileira ${seat.row}',
      'assento ${seat.number}',
      ?widget.price?.words,
    ].join(', '),
    onTap: () => widget.onTouch(seat),
  );
}
