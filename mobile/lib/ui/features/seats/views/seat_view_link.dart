import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/seat_view.dart';
import 'package:soldout/ui/core/widgets/link_button.dart';

/// Leads to the other way to see the same seats.
class const SeatViewLink({
  required final SeatView view,
  required final ValueChanged<SeatView> onShow,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => switch (view) {
    .map => LinkButton(
      label: 'Ver em lista',
      icon: .list,
      onPressed: () => onShow(.list),
    ),
    .list => LinkButton(
      label: 'Ver no mapa',
      icon: .seats,
      onPressed: () => onShow(.map),
    ),
  };
}
