import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/app_shell.dart';
import 'package:soldout/config/gate_routes.dart';
import 'package:soldout/data/repositories/notice_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/services/link_service.dart';
import 'package:soldout/data/services/screen_service.dart';
import 'package:soldout/data/services/share_service.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/pix_charge.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/follow_line_use_case.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/features/account/view_models/account_view_model.dart';
import 'package:soldout/ui/features/account/views/account_screen.dart';
import 'package:soldout/ui/features/account/views/demo_switches.dart';
import 'package:soldout/ui/features/checkout/view_models/checkout_view_model.dart';
import 'package:soldout/ui/features/checkout/views/checkout_screen.dart';
import 'package:soldout/ui/features/events/view_models/event_view_model.dart';
import 'package:soldout/ui/features/events/views/event_beside_list.dart';
import 'package:soldout/ui/features/events/views/event_screen.dart';
import 'package:soldout/ui/features/events/views/event_words.dart';
import 'package:soldout/ui/features/events/views/events_screen.dart';
import 'package:soldout/ui/features/orders/view_models/order_view_model.dart';
import 'package:soldout/ui/features/orders/view_models/orders_view_model.dart';
import 'package:soldout/ui/features/orders/views/order_screen.dart';
import 'package:soldout/ui/features/orders/views/orders_screen.dart';
import 'package:soldout/ui/features/pending/view_models/pending_view_model.dart';
import 'package:soldout/ui/features/seats/view_models/seats_view_model.dart';
import 'package:soldout/ui/features/seats/views/seats_screen.dart';
import 'package:soldout/ui/features/tickets/view_models/event_tickets_view_model.dart';
import 'package:soldout/ui/features/tickets/view_models/tickets_view_model.dart';
import 'package:soldout/ui/features/tickets/views/event_tickets_screen.dart';
import 'package:soldout/ui/features/tickets/views/tickets_screen.dart';
import 'package:soldout/ui/features/waiting_room/view_models/waiting_room_view_model.dart';
import 'package:soldout/ui/features/waiting_room/views/waiting_room_screen.dart';

const _events = '/eventos';
const _tickets = '/ingressos';
const _account = '/conta';
const _checkout = '/checkout';
const _orders = '/pedidos';

/// Tells whoever asked for a place in the line from who comes back to theirs.
const _joining = 'entrar';

final _uuid = RegExp(
  r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$',
  caseSensitive: false,
);

/// Only here a screen is tied to an address, the same as on the site when it
/// has the screen too. A screen says what the person wants, and the way there
/// is decided here. A notice also leads somewhere, with the app closed or open.
GoRouter buildRouter(
  AppConfig config, {
  required NoticeRepository notices,
  required OpenCamera openCamera,
}) {
  final wholeScreen = GlobalKey<NavigatorState>();
  final scrolls = [for (final _ in HomeTab.values) ScrollController()];
  final [events, tickets, gate, account] = scrolls;
  final router = GoRouter(
    navigatorKey: wholeScreen,
    initialLocation: switch (notices.opening) {
      final opening? => _placeOf(opening),
      null => _events,
    },
    // A link may come from anywhere, and lead nowhere.
    onException: (_, _, router) => router.go(_events),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MultiProvider(
          providers: _forAllTabs(),
          builder: (context, _) => AppShell(
            shell: shell,
            scrolls: scrolls,
            onGoOn: (item) => _goOnWith(context, item),
          ),
        ),
        branches: [
          // One for each HomeTab, in the same order.
          StatefulShellBranch(
            routes: [_eventsRoute(events, _eventRoute(config, wholeScreen))],
          ),
          StatefulShellBranch(
            routes: [_ticketsRoute(tickets, _openTicketsRoute(wholeScreen))],
          ),
          StatefulShellBranch(
            routes: [
              gateRoute(
                gate,
                wholeScreen: wholeScreen,
                openCamera: openCamera,
                otherwise: _account,
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [_accountRoute(account, config), _ordersRoute()],
          ),
        ],
      ),
      _checkoutRoute(),
      _orderRoute(config),
    ],
  );
  // For as long as there is an app.
  notices.touched.listen((notice) => router.go(_placeOf(notice)));
  return router;
}

/// What goes on whatever the tab.
List<SingleChildWidget> _forAllTabs() => [
  ChangeNotifierProvider(
    create: (context) => PendingViewModel(
      pending: context.read(),
      check: context.read(),
      clock: context.read(),
    ),
  ),
  ChangeNotifierProvider(
    create: (context) => TicketsViewModel(
      tickets: context.read(),
      sessions: context.read(),
      remindOfEvents: context.read(),
      clock: context.read(),
    ),
  ),
];

GoRoute _eventsRoute(ScrollController scroll, GoRoute event) => GoRoute(
  path: _events,
  builder: (context, _) => PrimaryScrollController(
    controller: scroll,
    child: _listOfEvents(context),
  ),
  routes: [event],
);

/// On its tab, or beside the event that is open.
Widget _listOfEvents(BuildContext context, {String? openId}) => EventsScreen(
  viewModel: context.read(),
  onOpenEvent: (id) => context.go('$_events/$id'),
  onSeeTickets: () => context.go(_tickets),
  openId: openId,
);

/// From here on the tabs are gone: the person is on the way to buy.
GoRoute _eventRoute(AppConfig config, GlobalKey<NavigatorState> wholeScreen) =>
    GoRoute(
      path: ':id',
      parentNavigatorKey: wholeScreen,
      redirect: _onlyWithId,
      builder: (_, state) => EventBesideList(
        list: (context) => _listOfEvents(context, openId: _idIn(state)),
        event: ({required isBesideList}) =>
            _openEvent(_idIn(state), config, isBesideList: isBesideList),
      ),
      routes: [_seatsRoute(wholeScreen), _lineRoute(wholeScreen)],
    );

Widget _openEvent(String id, AppConfig config, {required bool isBesideList}) =>
    ChangeNotifierProvider(
      key: ValueKey(id),
      create: (context) {
        final viewModel = EventViewModel(
          eventId: id,
          events: context.read(),
          seats: context.read(),
          sessions: context.read(),
          pending: context.read(),
          followLine: context.read(),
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
        onChooseSeats: (sectorId) => context.go(
          Uri(
            path: '$_events/$id/assentos',
            queryParameters: sectorId == null ? null : {'setor': sectorId},
          ).toString(),
        ),
        onJoinLine: () => context.go(_lineOf(id, isJoining: true)),
        onContinue: (item) => _goOnWith(context, item),
        isBesideList: isBesideList,
      ),
    );

GoRoute _seatsRoute(GlobalKey<NavigatorState> wholeScreen) => GoRoute(
  path: 'assentos',
  parentNavigatorKey: wholeScreen,
  builder: (_, state) => ChangeNotifierProvider(
    key: ValueKey(_idIn(state)),
    create: (context) {
      final viewModel = SeatsViewModel(
        eventId: _idIn(state),
        events: context.read(),
        seats: context.read(),
        holds: context.read(),
        holdSeats: context.read(),
        line: context.read(),
        followLine: context.read(),
        pending: context.read(),
        sessions: context.read(),
        settings: context.read(),
        clock: context.read(),
        sectorId: state.uri.queryParameters['setor'],
      );
      unawaited(viewModel.load.execute());
      return viewModel;
    },
    builder: (context, _) => SeatsScreen(
      viewModel: context.read(),
      onBack: context.pop,
      onSeeEvents: () => context.go(_events),
      onPay: (hold) => unawaited(context.push('$_checkout/${hold.id}')),
      onJoinLine: () => context.go(_lineOf(_idIn(state), isJoining: true)),
      onSeePlace: () => context.go(_lineOf(_idIn(state))),
    ),
  ),
);

GoRoute _lineRoute(GlobalKey<NavigatorState> wholeScreen) => GoRoute(
  path: 'fila',
  parentNavigatorKey: wholeScreen,
  builder: (_, state) => ChangeNotifierProvider(
    key: ValueKey(_idIn(state)),
    create: (context) {
      final viewModel = WaitingRoomViewModel(
        eventId: _idIn(state),
        isJoining: state.uri.queryParameters.containsKey(_joining),
        line: context.read(),
        followLine: context.read(),
        scheduleNotice: context.read(),
        notices: context.read(),
        events: context.read(),
        pending: context.read(),
        sessions: context.read(),
        clock: context.read(),
      );
      unawaited(viewModel.load.execute());
      return viewModel;
    },
    builder: (context, _) => WaitingRoomScreen(
      viewModel: context.read(),
      onBack: context.pop,
      // The line is behind the person, and is not there to go back to.
      onTurn: () => context.go(_seatsOf(_idIn(state))),
    ),
  ),
);

/// On top of wherever the person is: what they left halfway is one touch away
/// from any place.
GoRoute _checkoutRoute() => GoRoute(
  path: '$_checkout/:id',
  redirect: _onlyWithId,
  builder: (_, state) => ChangeNotifierProvider(
    key: ValueKey(_idIn(state)),
    create: (context) {
      final viewModel = CheckoutViewModel(
        holdId: _idIn(state),
        holds: context.read(),
        orders: context.read(),
        placeOrder: context.read(),
        pending: context.read(),
        sessions: context.read(),
        clock: context.read(),
      );
      unawaited(viewModel.load.execute());
      return viewModel;
    },
    builder: (context, _) => CheckoutScreen(
      viewModel: context.read(),
      onBack: () => _goBack(context),
      onSeeEvents: () => context.go(_events),
      onChooseAgain: (hold) => context.go(_seatsOf(hold.eventId)),
      // There is nothing to pay for anymore in what is behind it.
      onOrdered: (order) => unawaited(
        (GoRouter.of(context)..go(_events)).push('$_orders/${order.id}'),
      ),
    ),
  ),
);

GoRoute _orderRoute(AppConfig config) => GoRoute(
  path: '$_orders/:id',
  redirect: _onlyWithId,
  builder: (_, state) => ChangeNotifierProvider(
    key: ValueKey(_idIn(state)),
    create: (context) {
      final viewModel = OrderViewModel(
        orderId: _idIn(state),
        orders: context.read(),
        pending: context.read(),
        tickets: context.read(),
        sessions: context.read(),
        clock: context.read(),
      );
      unawaited(viewModel.load.execute());
      return viewModel;
    },
    builder: (context, _) => OrderScreen(
      viewModel: context.read(),
      onBack: () => _goBack(context),
      onSeeEvents: () => context.go(_events),
      onChooseAgain: (order) => context.go(_seatsOf(order.eventId)),
      onOpenBank: (pix) => unawaited(_openBank(context, pix, config: config)),
      onSeeTickets: () => context.go(_tickets),
    ),
  ),
);

GoRoute _ticketsRoute(ScrollController scroll, GoRoute open) => GoRoute(
  path: _tickets,
  builder: (context, _) => PrimaryScrollController(
    controller: scroll,
    child: TicketsScreen(
      viewModel: context.read(),
      onOpen: (event) => context.go('$_tickets/${event.eventId}'),
      onSeeEvents: () => context.go(_events),
    ),
  ),
  routes: [open],
);

/// The tabs are gone here too: the person is at the door.
GoRoute _openTicketsRoute(GlobalKey<NavigatorState> wholeScreen) => GoRoute(
  path: ':id',
  parentNavigatorKey: wholeScreen,
  redirect: (_, state) => _hasId(state) ? null : _tickets,
  builder: (_, state) => ChangeNotifierProvider(
    key: ValueKey(_idIn(state)),
    create: (context) => EventTicketsViewModel(
      eventId: _idIn(state),
      tickets: context.read(),
      clock: context.read(),
    ),
    builder: (context, _) {
      final screen = context.read<ScreenService>();
      return EventTicketsScreen(
        viewModel: context.read(),
        onClose: context.pop,
        onLight: () => unawaited(screen.light()),
        onDim: () => unawaited(screen.dim()),
      );
    },
  ),
);

GoRoute _accountRoute(ScrollController scroll, AppConfig config) => GoRoute(
  path: _account,
  builder: (_, _) => PrimaryScrollController(
    controller: scroll,
    child: ChangeNotifierProvider(
      create: (context) => AccountViewModel(
        sessions: context.read(),
        pending: context.read(),
        tickets: context.read(),
        signOut: context.read(),
        scheduleTurnNotice: context.read(),
        remindOfEvents: context.read(),
        notices: context.read(),
        clock: context.read(),
      ),
      builder: (context, _) => AccountScreen(
        viewModel: context.read(),
        demo: _switchesOf(config, context),
        version: AppConfig.version,
        onSeeOrders: () => unawaited(context.push(_orders)),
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

GoRoute _ordersRoute() => GoRoute(
  path: _orders,
  builder: (_, _) => ChangeNotifierProvider(
    create: (context) {
      final viewModel = OrdersViewModel(
        orders: context.read(),
        sessions: context.read(),
        clock: context.read(),
      );
      unawaited(viewModel.load.execute());
      return viewModel;
    },
    builder: (context, _) => OrdersScreen(
      viewModel: context.read(),
      onBack: () => _goBack(context, otherwise: _account),
      onOpen: (order) => unawaited(context.push('$_orders/${order.id}')),
      onSeeEvents: () => context.go(_events),
    ),
  ),
);

String _idIn(GoRouterState state) => state.pathParameters['id'] ?? '';

bool _hasId(GoRouterState state) => _uuid.hasMatch(_idIn(state));

String? _onlyWithId(BuildContext _, GoRouterState state) =>
    _hasId(state) ? null : _events;

String _seatsOf(String eventId) => '$_events/$eventId/assentos';

String _lineOf(String eventId, {bool isJoining = false}) =>
    '$_events/$eventId/fila${isJoining ? '?$_joining=sim' : ''}';

/// The turn has to be confirmed by the server, and it is in the line that the
/// app asks for it. The day of the event is for the ticket.
String _placeOf(NoticeKey notice) => switch (notice.kind) {
  .turn => _lineOf(notice.eventId),
  .eventDay => '$_tickets/${notice.eventId}',
};

/// Back to what was left halfway. Before there are seats, the event comes
/// behind it: there is still a lot to decide.
void _goOnWith(BuildContext context, PendingItem item) => switch (item.kind) {
  .hold => unawaited(context.push('$_checkout/${item.id}')),
  .pix || .card => unawaited(context.push('$_orders/${item.id}')),
  .pass => context.go(_seatsOf(item.eventId)),
  .line => context.go(_lineOf(item.eventId)),
};

/// A link may open a screen with nothing behind it.
void _goBack(BuildContext context, {String otherwise = _events}) =>
    context.canPop() ? context.pop() : context.go(otherwise);

DemoSwitches? _switchesOf(AppConfig config, BuildContext context) =>
    switch (config) {
      AppConfig(
        demoInternet: final internet?,
        demoCrowd: final crowd?,
        hurryDemoLines: final hurry,
        callDemoGate: final callGate,
      ) =>
        DemoSwitches(
          internet: internet,
          crowd: crowd,
          onHurryLines: hurry == null
              ? null
              : () => unawaited(_hurryLines(context, hurry)),
          onChangePerson: callGate == null
              ? null
              : () => unawaited(_changePerson(context, callGate)),
        ),
      _ => null,
    };

/// Whoever is in a line hears of its new pace at once, and not when it would be
/// time to ask again.
Future<void> _hurryLines(BuildContext context, VoidCallback hurry) async {
  final pending = context.read<PendingRepository>();
  final followLine = context.read<FollowLineUseCase>();
  hurry();
  for (final item in await pending.watch().first) {
    if (item.kind == .line) await followLine.find(item.eventId);
  }
}

/// Gives the phone to somebody else, and leads to where their work is. What
/// each one had is kept by the server of the demo.
Future<void> _changePerson(BuildContext context, VoidCallback callGate) async {
  final AccountViewModel(:state, :signOut, :signIn) = context.read();
  final wasAtGate = state.session?.worksAtGate ?? false;
  if (state.session != null) await signOut.execute();
  if (!wasAtGate) callGate();
  await signIn.execute(.signIn);
  if (context.mounted) context.go(wasAtGate ? _events : gatePath);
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

/// The app of the bank is a page of the site, that plays its part. The demo has
/// no site, and brings its own.
Future<void> _openBank(
  BuildContext context,
  PixCharge pix, {
  required AppConfig config,
}) async {
  if (config.demoBank case final bank?) {
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(builder: (_) => bank(pix.id), fullscreenDialog: true),
    );
    return;
  }
  final page = config.siteUrl.resolve('/banco/${pix.id}');
  final hasOpened = await context.read<LinkService>().openPage(page);
  if (hasOpened || !context.mounted) return;
  showPassingNotice(context, 'Não deu para abrir o site neste aparelho.');
}
