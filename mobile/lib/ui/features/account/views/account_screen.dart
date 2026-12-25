import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';
import 'package:soldout/ui/core/widgets/tab_page.dart';
import 'package:soldout/ui/features/account/views/demo_note.dart';

class const AccountScreen({
  required final bool isDemo,
  required final VoidCallback onSeeLicenses,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TabPage(
    title: 'Conta',
    children: [
      if (isDemo) ...[const DemoNote(), const SizedBox(height: AppSpacing.xl)],
      RuledList(
        isClosed: true,
        children: [
          ListRow(label: 'Licenças', icon: .next, onTap: onSeeLicenses),
        ],
      ),
    ],
  );
}
