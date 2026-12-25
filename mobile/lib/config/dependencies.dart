import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/network.dart';
import 'package:soldout/data/repositories/cached_event_repository.dart';
import 'package:soldout/data/repositories/database_settings_repository.dart';
import 'package:soldout/data/repositories/event_repository.dart';
import 'package:soldout/data/repositories/live_seat_repository.dart';
import 'package:soldout/data/repositories/seat_repository.dart';
import 'package:soldout/data/repositories/settings_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/catalog_api_service.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/data/services/http/access_token_source.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/data/services/link_service.dart';
import 'package:soldout/data/services/seat_stream_service.dart';
import 'package:soldout/data/services/share_service.dart';
import 'package:soldout/domain/models/server_clock.dart';

/// Everything that the screens ask for. They ask by the interface, and only
/// here someone knows who answers.
List<SingleChildWidget> buildDependencies({
  required AppConfig config,
  required http.Client network,
  required AppDatabase database,
}) {
  final clock = ServerClock();
  const tokens = _NobodyIsIn();
  final api = ApiHttpClient(
    siteUrl: config.siteUrl,
    inner: buildClient(network: network, clock: clock, tokens: tokens),
  );
  return [
    Provider(
      lazy: false,
      create: (_) => database,
      dispose: (_, database) => unawaited(database.close()),
    ),
    Provider.value(value: clock),
    Provider<EventRepository>(
      create: (_) => CachedEventRepository(
        catalog: CatalogApiService(http: api),
        database: database,
        clock: clock,
      ),
    ),
    Provider<SeatRepository>(
      create: (_) => LiveSeatRepository(
        booking: BookingApiService(http: api),
        stream: SeatStreamService(
          siteUrl: config.siteUrl,
          // The repository opens the stream again by itself, in its own time.
          http: buildClient(
            network: network,
            clock: clock,
            tokens: tokens,
            retries: 0,
          ),
        ),
      ),
    ),
    Provider<SettingsRepository>(
      create: (_) => DatabaseSettingsRepository(database: database),
    ),
    Provider(create: (_) => const LinkService()),
    Provider(create: (_) => ShareService()),
  ];
}

/// There is no login yet: the events are open to anyone (the login comes in
/// milestone A2 of docs/mobile/05-todo.md).
class const _NobodyIsIn() implements AccessTokenSource {
  @override
  Future<String?> freshToken({String? refused}) async => null;
}
