import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/tab_page.dart';

/// The tickets come in milestone A5 of docs/mobile/05-todo.md. Until then the
/// screen cannot say that there are none: who buys on the site has them there.
class const TicketsScreen({required final VoidCallback onSeeEvents, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TabPage(
    title: 'Ingressos',
    children: [
      const Text(
        'Por enquanto, seus ingressos ficam no site. No app, eles chegam em '
        'breve.',
      ),
      const SizedBox(height: AppSpacing.xl),
      ActionButton(label: 'Ver eventos', onPressed: onSeeEvents),
    ],
  );
}
