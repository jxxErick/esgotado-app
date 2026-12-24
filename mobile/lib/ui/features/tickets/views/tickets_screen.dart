import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/tab_page.dart';

class const TicketsScreen({required final VoidCallback onSeeEvents, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TabPage(
    title: 'Ingressos',
    children: [
      const Text(
        'Você ainda não tem ingressos. Eles aparecem aqui assim que o '
        'pagamento é aprovado.',
      ),
      const SizedBox(height: AppSpacing.xl),
      ActionButton(label: 'Ver eventos', onPressed: onSeeEvents),
    ],
  );
}
