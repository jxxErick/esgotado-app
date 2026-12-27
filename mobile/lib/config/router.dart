import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/data/services/link_service.dart';
import 'package:soldout/data/services/share_service.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/widgets/adaptive_tabs.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/features/account/view_models/account_view_model.dart';
import 'package:soldout/ui/features/account/views/account_screen.dart';
import 'package:soldout/ui/features/events/view_models/event_view_model.dart';
import 'package:soldout/ui/features/events/view_models/events_view_model.dart';
import 'package:soldout/ui/features/events/views/event_screen.dart';
import 'package:soldout/ui/features/events/views/event_words.dart';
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

final _uuid = RegExp(
  r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$',
  caseSensitive: false,
);

/// Only here a screen is tied to an address, the same as on the site when it
/// has the screen too. A screen says what the person wants, and the way there
/// is decided here.
GoRouter buildRouter(AppConfig config) {
  final wholeScreen = GlobalKey<NavigatorState>();
  final scrolls = [for (final _ in _tabs) ScrollController()];
  final [events, tickets, account] = scrolls;
  return GoRouter(
    navigatorKey: wholeScreen,
    initialLocation: _events,
    // A link may come from anywhere, and lead nowhere.
    onException: (_, _, router) => router.go(_events),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, _, shell) => AdaptiveTabs(
          tabs: _tabs,
          current: shell.currentIndex,
          onSelected: (tab) {
            final isOpen = tab == shell.currentIndex;
            if (isOpen) _toTheTop(context, scrolls[tab]);
            // Touching the open tab goes back to its first screen.
            shell.goBranch(tab, initialLocation: isOpen);
          },
          child: shell,
        ),
        branches: [
          StatefulShellBranch(
            routes: [_eventsRoute(events, _eventRoute(config, wholeScreen))],
          ),
          StatefulShellBranch(routes: [_ticketsRoute(tickets)]),
          StatefulShellBranch(routes: [_accountRoute(account, config)]),
        ],
      ),
    ],
  );
}

GoRoute _eventsRoute(ScrollController scroll, GoRoute event) => GoRoute(
  path: _events,
  builder: (_, _) => PrimaryScrollController(
    controller: scroll,
    child: ChangeNotifierProvider(
      create: (context) {
        final viewModel = EventsViewModel(
          events: context.read(),
          settings: context.read(),
          clock: context.read(),
        );
        unawaited(viewModel.open.execute());
        return viewModel;
      },
      builder: (context, _) => EventsScreen(
        viewModel: context.read(),
        onOpenEvent: (id) => context.go('$_events/$id'),
        onSeeTickets: () => context.go(_tickets),
      ),
    ),
  ),
  routes: [event],
);

/// From here on the tabs are gone: the person is on the way to buy.
GoRoute _eventRoute(AppConfig config, GlobalKey<NavigatorState> wholeScreen) =>
    GoRoute(
      path: ':id',
      parentNavigatorKey: wholeScreen,
      redirect: (_, state) => _uuid.hasMatch(_idIn(state)) ? null : _events,
      builder: (_, state) => ChangeNotifierProvider(
        key: ValueKey(_idIn(state)),
        create: (context) {
          final viewModel = EventViewModel(
            eventId: _idIn(state),
            events: context.read(),
            seats: context.read(),
            sessions: context.read(),
            clock: context.read(),
          );
          unawaited(viewModel.load.execute());
          return viewModel;
        },
        builder: (context, _) => EventScreen(
          viewModel: context.read(),
          onBack: context.pop,
          onShare: (event, from) =>
              unawaited(_share(context, event, from: from, config: config)),
          onSeeOnMap: (event) =>
              context.read<LinkService>().openMap(event.placeOnMap),
          onChooseSeats: (_) => _sayNotYet(context),
          onJoinLine: () => _sayNotYet(context),
        ),
      ),
    );

GoRoute _ticketsRoute(ScrollController scroll) => GoRoute(
  path: _tickets,
  builder: (context, _) => PrimaryScrollController(
    controller: scroll,
    child: TicketsScreen(onSeeEvents: () => context.go(_events)),
  ),
);

GoRoute _accountRoute(ScrollController scroll, AppConfig config) => GoRoute(
  path: _account,
  builder: (_, _) => PrimaryScrollController(
    controller: scroll,
    child: ChangeNotifierProvider(
      create: (context) =>
          AccountViewModel(sessions: context.read(), signOut: context.read()),
      builder: (context, _) => AccountScreen(
        viewModel: context.read(),
        isDemo: config.isDemo,
        version: AppConfig.version,
        onSeeLicenses: () => context.go('$_account/licencas'),
      ),
    ),
  ),
  routes: [
    GoRoute(
      path: 'licencas',
      builder: (_, _) => const LicensePage(
        applicationName: 'Esgotado',
        applicationVersion: AppConfig.version,
      ),
    ),
  ],
);

String _idIn(GoRouterState state) => state.pathParameters['id'] ?? '';

void _toTheTop(BuildContext context, ScrollController scroll) {
  if (!scroll.hasClients) return;
  if (MediaQuery.disableAnimationsOf(context)) return scroll.jumpTo(0);
  scroll.animateTo(0, duration: AppMotion.page, curve: Curves.easeOut);
}

Future<void> _share(
  BuildContext context,
  EventDetails event, {
  required Rect from,
  required AppConfig config,
}) => context.read<ShareService>().share(
  event.invitation(
    now: context.read<ServerClock>().now(),
    page: config.isDemo ? null : config.siteUrl.resolve('$_events/${event.id}'),
  ),
  subject: event.title,
  from: from,
);

/// The seats come in milestone A3 of docs/mobile/05-todo.md, and the line in
/// A6.
void _sayNotYet(BuildContext context) => showPassingNotice(
  context,
  'Por enquanto a compra é pelo site. No app, ela chega em breve.',
);
