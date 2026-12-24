import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'architecture_rules.dart';

void main() {
  test('lib/ keeps every rule', () {
    final lib = _readLib();

    expect(lib.files.map((file) => file.path), contains('main.dart'));
    expect(breaches(lib), isEmpty);
  });

  test('a project with everything in its place breaks nothing', () {
    expect(breaches(_project()), isEmpty);
  });

  group('a mistake is caught:', () {
    for (final mistake in _mistakes) {
      test('${mistake.rule}, ${mistake.what}', () {
        final found = breaches(_project({mistake.path: mistake.source}));

        expect(found, isNotEmpty);
        expect(
          found,
          everyElement(startsWith('${mistake.rule} ${mistake.path}: ')),
        );
      });
    }
  });

  test('comments and texts are not code', () {
    final file = SourceFile('domain/models/hold.dart', '''
/// Never DateTime.now() here, it's the phone's.
class const Hold() {
  // print('x')
  static const help = 'print() and "DateTime.now()"';
  /* class HoldService; */
}
''');

    expect(file.types, ['Hold']);
    expect(breaches(SourceTree([file])), isEmpty);
  });
}

SourceTree _readLib() => SourceTree([
  for (final entry in Directory('lib').listSync(recursive: true))
    if (entry is File && _isWrittenByHand(entry.path))
      SourceFile(
        entry.path.replaceAll(r'\', '/').replaceFirst('lib/', ''),
        entry.readAsStringSync(),
      ),
]);

bool _isWrittenByHand(String path) =>
    path.endsWith('.dart') &&
    !path.endsWith('.g.dart') &&
    !path.endsWith('.freezed.dart');

SourceTree _project([Map<String, String> changed = const {}]) => SourceTree([
  for (final MapEntry(key: path, value: source) in {
    ..._everythingInPlace,
    ...changed,
  }.entries)
    SourceFile(path, source),
]);

String _source(String code, {List<String> imports = const []}) => [
  for (final target in imports)
    "import '${target.contains(':') ? target : 'package:soldout/$target'}';",
  code,
].join('\n');

final _everythingInPlace = <String, String>{
  'main.dart': _source(
    'void main() {}',
    imports: ['app.dart', 'config/dependencies.dart'],
  ),
  'main_demo.dart': _source(
    'void main() {}',
    imports: ['app.dart', 'demo/demo_http_client.dart'],
  ),
  'app.dart': _source(
    'class const SoldoutApp();',
    imports: ['config/router.dart', 'ui/core/theme/app_theme.dart'],
  ),
  'config/router.dart': _source(
    'GoRouter buildRouter() => GoRouter();',
    imports: [
      'package:go_router/go_router.dart',
      'ui/features/tickets/views/tickets_screen.dart',
    ],
  ),
  'config/dependencies.dart': _source(
    '',
    imports: [
      'data/repositories/cached_ticket_repository.dart',
      'data/services/http/authenticated_client.dart',
    ],
  ),
  'data/models/ticket_api_model.dart': _source(
    'class const TicketApiModel(final String id);\n'
    'enum TicketTypeApiModel { full, half, unknown }',
    imports: ['package:json_annotation/json_annotation.dart'],
  ),
  'data/services/ticket_api_service.dart': _source(
    'class TicketApiService();',
    imports: ['data/models/ticket_api_model.dart'],
  ),
  'data/services/http/access_token_source.dart':
      'abstract interface class AccessTokenSource;',
  'data/services/http/authenticated_client.dart': _source(
    'class AuthenticatedClient();',
    imports: ['data/services/http/access_token_source.dart'],
  ),
  'data/repositories/ticket_repository.dart': _source(
    'abstract interface class TicketRepository;',
    imports: ['domain/models/ticket.dart'],
  ),
  'data/repositories/cached_ticket_repository.dart': _source(
    'class CachedTicketRepository({required final TicketApiService _api})\n'
    '    implements TicketRepository;',
    imports: [
      'data/repositories/ticket_repository.dart',
      'data/services/ticket_api_service.dart',
      'domain/models/server_clock.dart',
    ],
  ),
  'data/repositories/pending_repository.dart':
      'abstract interface class PendingRepository;',
  'domain/models/ticket.dart': _source(
    'sealed class Ticket;',
    imports: ['package:freezed_annotation/freezed_annotation.dart'],
  ),
  'domain/models/server_clock.dart': _source(
    'class ServerClock() { DateTime now() => clock.now(); }',
    imports: ['package:clock/clock.dart'],
  ),
  'domain/use_cases/sign_out_use_case.dart': _source(
    'class SignOutUseCase();',
    imports: [
      'data/repositories/pending_repository.dart',
      'data/repositories/ticket_repository.dart',
    ],
  ),
  'ui/core/command.dart': 'abstract class Command<T>;',
  'ui/core/theme/app_theme.dart': 'abstract final class AppTheme;',
  'ui/core/widgets/ticket_stub.dart': _source(
    'class const TicketStub() extends StatelessWidget;',
    imports: [
      'package:material_ui/material_ui.dart',
      'ui/core/theme/app_theme.dart',
    ],
  ),
  'ui/features/seats/views/seats_screen.dart': 'class SeatsScreen();',
  'ui/features/tickets/view_models/tickets_state.dart':
      'final class const TicketsState();',
  'ui/features/tickets/view_models/tickets_view_model.dart': _source(
    'class TicketsViewModel() extends ChangeNotifier;',
    imports: [
      'package:flutter/foundation.dart',
      'data/repositories/ticket_repository.dart',
      'domain/models/ticket.dart',
      'domain/use_cases/sign_out_use_case.dart',
      'ui/core/command.dart',
      'ui/features/tickets/view_models/tickets_state.dart',
    ],
  ),
  'ui/features/tickets/views/tickets_screen.dart': _source(
    'class TicketsScreen();',
    imports: [
      'package:material_ui/material_ui.dart',
      'domain/models/ticket.dart',
      'ui/core/widgets/ticket_stub.dart',
      'ui/features/tickets/view_models/tickets_view_model.dart',
    ],
  ),
  'demo/demo_http_client.dart': _source(
    'class DemoHttpClient() { final opened = DateTime.now(); }',
    imports: ['package:http/http.dart'],
  ),
};

class const _Mistake(
  final String rule,
  final String what, {
  required final String path,
  final List<String> imports = const [],
  final String code = '',
}) {
  String get source => _source(code, imports: imports);
}

const _ticketsScreen = 'ui/features/tickets/views/tickets_screen.dart';
const _ticketsViewModel =
    'ui/features/tickets/view_models/tickets_view_model.dart';

const _mistakes = <_Mistake>[
  _Mistake('M1', 'a folder that is not in the tree', path: 'utils/dates.dart'),
  _Mistake('M1', 'a file loose in the root', path: 'colors.dart'),
  _Mistake(
    'M1',
    'a folder by subject inside a layer',
    path: 'data/repositories/tickets/ticket_repository.dart',
  ),
  _Mistake(
    'M1',
    'a feature nobody planned',
    path: 'ui/features/news/views/news_screen.dart',
    code: 'class NewsScreen();',
  ),
  _Mistake(
    'M2',
    'a service that does not say so',
    path: 'data/services/ticket_api.dart',
    code: 'class TicketApi();',
  ),
  _Mistake(
    'M2',
    'a repository among the models',
    path: 'domain/models/order_repository.dart',
    code: 'abstract interface class OrderRepository;',
  ),
  _Mistake(
    'M2',
    'a screen outside the views',
    path: 'ui/core/widgets/login_screen.dart',
    code: 'class const LoginScreen();',
  ),
  _Mistake(
    'M3',
    'a model that knows Flutter',
    path: 'domain/models/seat.dart',
    imports: ['package:flutter/foundation.dart'],
  ),
  _Mistake(
    'M3',
    'a model that knows JSON',
    path: 'domain/models/seat.dart',
    imports: ['dart:convert'],
  ),
  _Mistake(
    'M3',
    'a use case that calls a service',
    path: 'domain/use_cases/hold_seats_use_case.dart',
    imports: ['data/services/ticket_api_service.dart'],
  ),
  _Mistake(
    'M4',
    'a screen that calls a repository',
    path: _ticketsScreen,
    imports: ['data/repositories/ticket_repository.dart'],
  ),
  _Mistake(
    'M4',
    'a screen that goes to the network',
    path: _ticketsScreen,
    imports: ['package:http/http.dart'],
  ),
  _Mistake(
    'M4',
    'a relative import, which hides nothing',
    path: _ticketsScreen,
    code: "import '../../../../data/services/ticket_api_service.dart';",
  ),
  _Mistake(
    'M5',
    'a view model that draws',
    path: _ticketsViewModel,
    imports: ['package:material_ui/material_ui.dart'],
  ),
  _Mistake(
    'M5',
    'a view model that calls a service',
    path: _ticketsViewModel,
    imports: ['data/services/ticket_api_service.dart'],
  ),
  _Mistake(
    'M6',
    'a feature that opens another',
    path: _ticketsScreen,
    imports: ['ui/features/seats/views/seats_screen.dart'],
  ),
  _Mistake(
    'M7',
    'a repository that calls another',
    path: 'data/repositories/cached_ticket_repository.dart',
    imports: [
      'data/repositories/pending_repository.dart',
      'data/repositories/ticket_repository.dart',
    ],
    code: 'class CachedTicketRepository() implements TicketRepository;',
  ),
  _Mistake(
    'M8',
    'a view model that picks how the tickets are kept',
    path: _ticketsViewModel,
    imports: ['data/repositories/cached_ticket_repository.dart'],
  ),
  _Mistake(
    'M9',
    'an app that ships the demo',
    path: 'config/dependencies.dart',
    imports: ['demo/demo_http_client.dart'],
  ),
  _Mistake(
    'M10',
    'a print left behind',
    path: 'data/services/ticket_api_service.dart',
    code: "class TicketApiService() { void open() => print('here'); }",
  ),
  _Mistake(
    'M10',
    'a deadline counted on the clock of the phone',
    path: 'domain/models/hold.dart',
    code: 'class Hold() { final now = DateTime.now(); }',
  ),
  _Mistake(
    'M11',
    'a service that knows who calls it',
    path: 'data/services/ticket_api_service.dart',
    imports: ['data/repositories/ticket_repository.dart'],
  ),
  _Mistake(
    'M11',
    'a shared piece that knows a feature',
    path: 'ui/core/widgets/ticket_stub.dart',
    imports: [_ticketsScreen],
  ),
];
