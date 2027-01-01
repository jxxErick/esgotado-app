import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/adaptive_tabs.dart';
import 'package:soldout/ui/features/pending/views/pending_bar.dart';
import 'package:soldout/ui/features/tickets/views/tickets_at_hand.dart';

/// The tabs. The router has a branch for each, in this order.
enum HomeTab(final AppIcon icon, final String label) {
  events(.events, 'Eventos'),
  tickets(.tickets, 'Ingressos'),
  account(.account, 'Conta'),
}

/// The first level of the app: the tabs, and what goes on whatever the tab.
class const AppShell({
  required final StatefulNavigationShell shell,

  /// What rolls in the first screen of each tab.
  required final List<ScrollController> scrolls,

  /// Back to what the person left halfway.
  required final ValueChanged<PendingItem> onGoOn,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TicketsAtHand(
    viewModel: context.read(),
    child: AdaptiveTabs(
      tabs: [
        for (final HomeTab(:icon, :label) in HomeTab.values)
          (icon: icon, label: label),
      ],
      current: shell.currentIndex,
      onSelected: (index) => _open(context, HomeTab.values[index]),
      overTabs: PendingBar(viewModel: context.read(), onOpen: onGoOn),
      child: shell,
    ),
  );

  /// Touching the open tab goes back to its first screen, and to its start.
  void _open(BuildContext context, HomeTab tab) {
    final isOpen = tab.index == shell.currentIndex;
    if (isOpen) _toTheTop(context, scrolls[tab.index]);
    shell.goBranch(tab.index, initialLocation: isOpen);
  }

  void _toTheTop(BuildContext context, ScrollController scroll) {
    if (!scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) return scroll.jumpTo(0);
    scroll.animateTo(0, duration: AppMotion.page, curve: Curves.easeOut);
  }
}
