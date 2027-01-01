import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/session.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/adaptive_tabs.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/features/pending/views/pending_bar.dart';
import 'package:soldout/ui/features/tickets/views/tickets_at_hand.dart';

/// The tabs. The router has a branch for each, in this order.
enum HomeTab(final AppIcon icon, final String label) {
  events(.events, 'Eventos'),
  tickets(.tickets, 'Ingressos'),

  /// Only for whoever works there.
  gate(.scan, 'Portaria'),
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
}) extends StatefulWidget {
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final ValueListenable<Session?> _session;

  HomeTab get _current => HomeTab.values[widget.shell.currentIndex];

  bool get _worksAtGate => _session.value?.worksAtGate ?? false;

  @override
  void initState() {
    super.initState();
    _session = context.read<SessionRepository>().session
      ..addListener(_leaveTheGate);
  }

  @override
  void dispose() {
    _session.removeListener(_leaveTheGate);
    super.dispose();
  }

  /// The server may say in the middle of the work that it is over, with the
  /// camera open on top of the tabs.
  void _leaveTheGate() {
    if (_current != .gate || _worksAtGate) return;
    widget.shell.goBranch(HomeTab.account.index, initialLocation: true);
    showPassingNotice(
      context,
      _session.value == null
          ? const SessionEndedFailure().sentence
          : 'Esta conta não trabalha mais na portaria.',
    );
  }

  @override
  Widget build(BuildContext context) => TicketsAtHand(
    viewModel: context.read(),
    child: ListenableBuilder(
      listenable: _session,
      builder: (context, _) {
        final tabs = [
          for (final tab in HomeTab.values)
            if (tab != .gate || _worksAtGate || tab == _current) tab,
        ];
        return AdaptiveTabs(
          tabs: [
            for (final HomeTab(:icon, :label) in tabs)
              (icon: icon, label: label),
          ],
          current: tabs.indexOf(_current),
          onSelected: (index) => _open(tabs[index]),
          overTabs: PendingBar(
            viewModel: context.read(),
            onOpen: widget.onGoOn,
          ),
          child: widget.shell,
        );
      },
    ),
  );

  /// Touching the open tab goes back to its first screen, and to its start.
  void _open(HomeTab tab) {
    final isOpen = tab == _current;
    if (isOpen) _toTheTop(widget.scrolls[tab.index]);
    widget.shell.goBranch(
      tab.index,
      // The camera of the gate only opens when asked to.
      initialLocation: isOpen || tab == .gate,
    );
  }

  void _toTheTop(ScrollController scroll) {
    if (!scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) return scroll.jumpTo(0);
    scroll.animateTo(0, duration: AppMotion.page, curve: Curves.easeOut);
  }
}
