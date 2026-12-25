import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';

/// The first screen of a tab: a title in the letter of the poster, and what
/// scrolls with it.
class const TabPage({
  required final String title,
  required final List<Widget> children,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: PageMargins(
        builder: (context, margins) => ListView(
          padding: margins.copyWith(
            top: AppSpacing.md,
            bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Lettering(title, style: AppText.screenTitle, isTitle: true),
            const SizedBox(height: AppSpacing.md),
            ...children,
          ],
        ),
      ),
    ),
  );
}
