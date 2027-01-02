import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/network.dart';
import 'package:soldout/data/repositories/cached_event_repository.dart';
import 'package:soldout/data/repositories/cached_ticket_repository.dart';
import 'package:soldout/data/repositories/check_in_repository.dart';
import 'package:soldout/data/repositories/database_pending_repository.dart';
import 'package:soldout/data/repositories/database_settings_repository.dart';
import 'package:soldout/data/repositories/event_repository.dart';
import 'package:soldout/data/repositories/hold_repository.dart';
import 'package:soldout/data/repositories/idempotent_hold_repository.dart';
import 'package:soldout/data/repositories/keycloak_session_repository.dart';
import 'package:soldout/data/repositories/live_seat_repository.dart';
import 'package:soldout/data/repositories/notice_repository.dart';
import 'package:soldout/data/repositories/order_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/remote_check_in_repository.dart';
import 'package:soldout/data/repositories/remote_order_repository.dart';
import 'package:soldout/data/repositories/remote_waiting_room_repository.dart';
import 'package:soldout/data/repositories/seat_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/data/repositories/settings_repository.dart';
import 'package:soldout/data/repositories/ticket_repository.dart';
import 'package:soldout/data/repositories/waiting_room_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/catalog_api_service.dart';
import 'package:soldout/data/services/check_in_api_service.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/data/services/link_service.dart';
import 'package:soldout/data/services/login_api_service.dart';
import 'package:soldout/data/services/login_page_service.dart';
import 'package:soldout/data/services/payment_api_service.dart';
import 'package:soldout/data/services/phone_service.dart';
import 'package:soldout/data/services/screen_service.dart';
import 'package:soldout/data/services/seat_stream_service.dart';
import 'package:soldout/data/services/share_service.dart';
import 'package:soldout/data/services/vault_service.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/check_pending_use_case.dart';
import 'package:soldout/domain/use_cases/follow_line_use_case.dart';
import 'package:soldout/domain/use_cases/hold_seats_use_case.dart';
import 'package:soldout/domain/use_cases/place_order_use_case.dart';
import 'package:soldout/domain/use_cases/remind_of_events_use_case.dart';
import 'package:soldout/domain/use_cases/schedule_turn_notice_use_case.dart';
import 'package:soldout/domain/use_cases/sign_out_use_case.dart';
import 'package:soldout/ui/features/events/view_models/events_view_model.dart';

/// Everything that the screens ask for. They ask by the interface, and only
/// here someone knows who answers.
///
/// It takes the time of reading the safe: the first screen already knows who is
/// in, what had been chosen, and how the lines were going.
Future<List<SingleChildWidget>> buildDependencies({
  required AppConfig config,
  required ServerClock clock,
  required http.Client network,
  required LoginPageService loginPage,
  required AppDatabase database,
  required NoticeRepository notices,
}) async {
  final client = buildClient(network: network, clock: clock);
  final api = ApiHttpClient(siteUrl: config.siteUrl, inner: client);
  final sessions = KeycloakSessionRepository(
    page: loginPage,
    api: LoginApiService(siteUrl: config.siteUrl, http: client),
    vault: const VaultService(),
    clock: clock,
  );
  final pending = DatabasePendingRepository(database: database);
  final (_, places) = await (sessions.restore(), pending.restore()).wait;
  final signed = ApiHttpClient(
    siteUrl: config.siteUrl,
    inner: buildClient(network: network, clock: clock, tokens: sessions),
  );
  final booking = BookingApiService(http: api, signed: signed);
  return [
    Provider(
      lazy: false,
      create: (_) => database,
      dispose: (_, database) => unawaited(database.close()),
    ),
    Provider.value(value: clock),
    Provider<SessionRepository>.value(value: sessions),
    Provider<EventRepository>(
      create: (_) => CachedEventRepository(
        catalog: CatalogApiService(http: api),
        database: database,
        clock: clock,
      ),
    ),
    Provider<SeatRepository>(
      create: (_) => LiveSeatRepository(
        booking: booking,
        stream: SeatStreamService(
          siteUrl: config.siteUrl,
          // The repository opens the stream again by itself, in its own time.
          http: buildClient(network: network, clock: clock, retries: 0),
        ),
      ),
    ),
    Provider<HoldRepository>(
      create: (_) => IdempotentHoldRepository(booking: booking, clock: clock),
    ),
    Provider<WaitingRoomRepository>(
      create: (_) => RemoteWaitingRoomRepository(
        booking: booking,
        clock: clock,
        known: places,
      ),
    ),
    Provider<OrderRepository>(
      create: (_) => RemoteOrderRepository(
        booking: booking,
        payments: PaymentApiService(signed: signed),
      ),
    ),
    Provider<TicketRepository>(
      create: (_) => CachedTicketRepository(
        booking: booking,
        database: database,
        clock: clock,
      ),
    ),
    Provider<CheckInRepository>(
      create: (_) => RemoteCheckInRepository(
        api: CheckInApiService(
          signed: signed,
          once: ApiHttpClient(
            siteUrl: config.siteUrl,
            inner: buildClient(
              network: network,
              clock: clock,
              tokens: sessions,
              retries: 0,
              answerWithin: RemoteCheckInRepository.patience,
            ),
          ),
        ),
        clock: clock,
      ),
    ),
    Provider<PendingRepository>.value(value: pending),
    Provider<SettingsRepository>(
      create: (_) => DatabaseSettingsRepository(database: database),
    ),
    Provider.value(value: notices),
    Provider(
      create: (context) => ScheduleTurnNoticeUseCase(
        pending: context.read(),
        settings: context.read(),
        notices: notices,
      ),
    ),
    Provider(
      create: (context) => RemindOfEventsUseCase(
        tickets: context.read(),
        settings: context.read(),
        notices: notices,
        clock: clock,
      ),
    ),
    Provider(
      create: (context) => FollowLineUseCase(
        line: context.read(),
        events: context.read(),
        pending: context.read(),
        notice: context.read(),
      ),
    ),
    Provider(
      create: (context) => HoldSeatsUseCase(
        holds: context.read(),
        pending: context.read(),
        line: context.read(),
        followLine: context.read(),
      ),
    ),
    Provider(
      create: (context) =>
          PlaceOrderUseCase(orders: context.read(), pending: context.read()),
    ),
    Provider(
      create: (context) => CheckPendingUseCase(
        pending: context.read(),
        holds: context.read(),
        orders: context.read(),
        tickets: context.read(),
        followLine: context.read(),
        clock: clock,
      ),
    ),
    Provider(
      create: (context) => SignOutUseCase(
        sessions: context.read(),
        seats: context.read(),
        line: context.read(),
        holds: context.read(),
        orders: context.read(),
        pending: context.read(),
        tickets: context.read(),
        checkIns: context.read(),
        notices: notices,
      ),
    ),
    // Wherever the list of events is, it is the same one.
    ChangeNotifierProvider(
      create: (context) {
        final viewModel = EventsViewModel(
          events: context.read(),
          settings: context.read(),
          clock: clock,
        );
        unawaited(viewModel.open.execute());
        return viewModel;
      },
    ),
    Provider(create: (_) => const LinkService()),
    Provider(create: (_) => const PhoneService()),
    Provider(create: (_) => const ScreenService()),
    Provider(create: (_) => ShareService()),
  ];
}
