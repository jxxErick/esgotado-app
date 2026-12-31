import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/paper_sheet.dart';

/// Says why Android has one more thing to ask, and whether the person wants to
/// go there.
Future<bool> explainAlarms(BuildContext context) async =>
    await showPaperSheet<bool>(context, sheet: (_) => const AlarmsSheet()) ??
    false;

/// What [explainAlarms] shows.
class const AlarmsSheet({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => PaperSheet(
    title: 'Falta uma permissão',
    children: [
      const Text(
        'Para tocar na hora certa, o Android pede também “Alarmes e '
        'lembretes”. Sem ela, ele pode atrasar o aviso em 1 hora ou mais, e o '
        'seu passe vale 15 minutos.',
      ),
      const SizedBox(height: AppSpacing.lg),
      ActionButton(
        label: 'Abrir os ajustes',
        onPressed: () => Navigator.pop(context, true),
      ),
      const SizedBox(height: AppSpacing.sm),
      ActionButton(
        label: 'Deixar assim',
        kind: .secondary,
        onPressed: () => Navigator.pop(context, false),
      ),
    ],
  );
}
