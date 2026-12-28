import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/ticket_type.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/two_way_choice.dart';

/// Who is going to sit there, and what it costs.
class const TicketChoice({
  required final NamedSeat seat,
  required final TicketType type,

  /// Null until the server says.
  required final Money? total,

  /// Without it there is nothing to choose.
  required final bool hasHalf,
  required final ValueChanged<TicketType>? onChosen,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: AppSpacing.sm,
    children: [
      MergeSemantics(
        child: Semantics(
          container: true,
          child: Row(
            crossAxisAlignment: .start,
            spacing: AppSpacing.md,
            children: [
              Expanded(
                child: Text(
                  '${seat.sector}, ${seat.row}${seat.number}',
                  style: AppText.bodyOf(context).strong,
                ),
              ),
              Text(total?.words ?? ''),
            ],
          ),
        ),
      ),
      if (hasHalf)
        TwoWayChoice<TicketType>(
          first: (value: .full, label: 'Inteira'),
          second: (value: .half, label: 'Meia'),
          chosen: type,
          onChosen: onChosen,
        ),
    ],
  );
}
