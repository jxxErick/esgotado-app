import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';

typedef AppTab = ({AppIcon icon, String label});

/// The first level of the app: the bar of each system or, on a wide screen, a
/// rail at the side.
class const AdaptiveTabs({
  required final List<AppTab> tabs,
  required final int current,
  required final ValueChanged<int> onSelected,

  /// The screen of the [current] tab.
  required final Widget child,

  /// Stays between the screen and the tabs, whatever the tab.
  final Widget? overTabs,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= AppSizes.wide;
    return PopScope(
      // Android goes back to the first tab, and only then out of the app.
      canPop: current == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onSelected(0);
      },
      child: Scaffold(
        body: isWide ? _besideRail(context) : child,
        bottomNavigationBar: isWide ? null : _bars(context),
      ),
    );
  }

  Widget _bars(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    children: [
      if (overTabs case final overTabs?)
        // The tabs below already stand clear of the edge of the phone.
        MediaQuery.removePadding(
          context: context,
          removeBottom: true,
          child: overTabs,
        ),
      MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: switch (Theme.of(context).platform) {
          .iOS || .macOS => _iPhoneBar(),
          _ => _androidBar(),
        },
      ),
    ],
  );

  Widget _androidBar() => DecoratedBox(
    position: .foreground,
    decoration: const BoxDecoration(border: Border(top: AppLines.ink)),
    child: NavigationBar(
      selectedIndex: current,
      onDestinationSelected: onSelected,
      destinations: [
        for (final (:icon, :label) in tabs)
          NavigationDestination(icon: AdaptiveIcon(icon), label: label),
      ],
    ),
  );

  Widget _iPhoneBar() => CupertinoTabBar(
    currentIndex: current,
    onTap: onSelected,
    inactiveColor: AppColors.inkSoft,
    iconSize: 26,
    height: 54,
    border: const Border(top: AppLines.ink),
    items: [
      for (final (:icon, :label) in tabs)
        BottomNavigationBarItem(icon: AdaptiveIcon(icon), label: label),
    ],
  );

  Widget _besideRail(BuildContext context) => Row(
    crossAxisAlignment: .stretch,
    children: [
      DecoratedBox(
        position: .foreground,
        decoration: const BoxDecoration(border: Border(right: AppLines.ink)),
        child: NavigationRail(
          selectedIndex: current,
          onDestinationSelected: onSelected,
          scrollable: true,
          destinations: [
            for (final (:icon, :label) in tabs)
              NavigationRailDestination(
                icon: AdaptiveIcon(icon),
                label: Text(label),
              ),
          ],
        ),
      ),
      Expanded(
        // The rail already stands clear of the notch.
        child: MediaQuery.removePadding(
          context: context,
          removeLeft: true,
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              Expanded(child: child),
              ?overTabs,
            ],
          ),
        ),
      ),
    ],
  );
}
