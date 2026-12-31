import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/widgets/focus_ring.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';

/// "1 de 2". A touch does the same as swiping the ticket away.
class const TicketPosition({
  required final int current,
  required final int count,
  required final VoidCallback onNext,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => MergeSemantics(
    // What is said has to be the button itself, or it would be said in vain.
    child: SaidOnce(
      news: current,
      child: TextButton(
        onPressed: onNext,
        style: const ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(AppColors.card),
          overlayColor: WidgetStatePropertyAll(Color(0x00000000)),
          backgroundBuilder: FocusRing.around,
        ),
        child: Semantics(
          hint: 'Passar para o próximo',
          child: Text(
            '${current + 1} de $count',
            semanticsLabel: 'Ingresso ${current + 1} de $count',
          ),
        ),
      ),
    ),
  );
}
