import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';

/// The first screen of a tab: a title in the letter of the poster, and what
/// scrolls with it.
class const TabPage({
  required final String title,
  required final List<Widget> children,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= AppSizes.wide;
    final margin = isWide ? AppSpacing.xl : AppSpacing.lg;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, room) => ListView(
            padding: .fromLTRB(
              max(margin, (room.maxWidth - AppSizes.column) / 2),
              AppSpacing.md,
              max(margin, (room.maxWidth - AppSizes.column) / 2),
              AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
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
}
