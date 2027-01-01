import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/pull_to_refresh.dart';

/// The first screen of a tab: a title in the letter of the poster, and what
/// scrolls with it.
class const TabPage({
  required final String title,
  required final List<Widget> children,

  /// Goes at the end, down at the bottom of the screen when there is room.
  final Widget? footer,

  /// What moves the screen forward, always in sight.
  final Widget? bottom,

  /// Asks for a newer page, when there is somebody to ask. Even a short one can
  /// be pulled.
  final RefreshCallback? onRefresh,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: bottom,
    body: SafeArea(
      bottom: false,
      child: switch (onRefresh) {
        final onRefresh? => PullToRefresh(onRefresh: onRefresh, child: _page()),
        null => _page(),
      },
    ),
  );

  Widget _page() => PageMargins(
    builder: (context, margins) {
      final end = AppSpacing.xl + MediaQuery.paddingOf(context).bottom;
      return CustomScrollView(
        physics: onRefresh == null
            ? null
            : const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: margins.copyWith(
              top: AppSpacing.md,
              bottom: footer == null ? end : AppSpacing.xl,
            ),
            sliver: SliverList.list(
              children: [
                Lettering(title, style: AppText.screenTitle, isTitle: true),
                const SizedBox(height: AppSpacing.md),
                ...children,
              ],
            ),
          ),
          if (footer != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: margins.copyWith(bottom: end),
                child: Align(alignment: .bottomCenter, child: footer),
              ),
            ),
        ],
      );
    },
  );
}
