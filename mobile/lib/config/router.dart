import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/ui/core/widgets/adaptive_tabs.dart';
import 'package:soldout/ui/features/account/views/account_screen.dart';
import 'package:soldout/ui/features/events/views/events_screen.dart';
import 'package:soldout/ui/features/tickets/views/tickets_screen.dart';

const _events = '/eventos';
const _tickets = '/ingressos';
const _account = '/conta';

const _tabs = <AppTab>[
  (icon: .events, label: 'Eventos'),
  (icon: .tickets, label: 'Ingressos'),
  (icon: .account, label: 'Conta'),
];

/// Only here a screen is tied to an address, the same as on the site when it
/// has the screen too. A screen says what the person wants, and the way there
/// is decided here.
GoRouter buildRouter(AppConfig config) => GoRouter(
  initialLocation: _events,
  // A link may come from anywhere, and lead nowhere.
  onException: (_, _, router) => router.go(_events),
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => AdaptiveTabs(
        tabs: _tabs,
        current: shell.currentIndex,
        // Touching the open tab goes back to its first screen.
        onSelected: (tab) =>
            shell.goBranch(tab, initialLocation: tab == shell.currentIndex),
        child: shell,
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: _events, builder: (_, _) => const EventsScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: _tickets,
              builder: (context, _) =>
                  TicketsScreen(onSeeEvents: () => context.go(_events)),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: _account,
              builder: (context, _) => AccountScreen(
                isDemo: config.isDemo,
                onSeeLicenses: () => context.go('$_account/licencas'),
              ),
              routes: [
                GoRoute(
                  path: 'licencas',
                  builder: (_, _) =>
                      const LicensePage(applicationName: 'Esgotado'),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);
