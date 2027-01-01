import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/models/login_api_model.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/data/services/http/access_token_source.dart';
import 'package:soldout/data/services/login_api_service.dart';
import 'package:soldout/data/services/login_page_service.dart';
import 'package:soldout/data/services/vault_service.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/session.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

/// Keeps the person in. What opens the API lasts minutes, and lives in memory;
/// what gets another one of those lasts weeks, and lives in the safe.
class KeycloakSessionRepository({
  required final LoginPageService _page,
  required final LoginApiService _api,
  required final VaultService _vault,
  required final ServerClock _clock,
}) implements SessionRepository, AccessTokenSource {
  static final _log = Logger('KeycloakSessionRepository');

  static const _entry = 'login';

  /// Who reads the tickets at the door, by the name of it in the realm.
  static const _gate = 'gate';

  /// A token about to end would end on the way to the server.
  static const _margin = Duration(seconds: 60);

  final _session = ValueNotifier<Session?>(null);
  _Login? _login;

  @override
  ValueListenable<Session?> get session => _session;

  /// Brings back who was in the last time. The app opens with what the safe
  /// says, and asks the server in the meantime: it starts the 30 days over, and
  /// tells if the login has ended.
  Future<void> restore() async {
    _login = await _read();
    _session.value = _login?.session;
    unawaited(_login == null ? _resume() : freshToken());
  }

  @override
  Future<Result<bool>> signIn(SignInPage page) async =>
      await _enter(await _page.open(page));

  @override
  Future<void> renew() => freshToken(refused: _login?.access?.token);

  @override
  Future<void> signOut() async {
    final login = _login;
    if (login == null) return;
    await _forget();
    // The person is already out: there is nothing to wait for.
    unawaited(_api.end(login.refreshToken));
  }

  @override
  Future<Result<String>> freshToken({String? refused}) async {
    final login = _login;
    if (login == null) return const Failed(SessionEndedFailure());
    if (login.access case (:final token, :final endsAt)
        when token != refused &&
            _clock.now().isBefore(endsAt.subtract(_margin))) {
      return Ok(token);
    }
    return await (login.renewal ??= _renew(login)
        .whenComplete(() => login.renewal = null));
  }

  Future<Result<String>> _renew(_Login login) async {
    final answer = await _api.renew(login.refreshToken);
    // Whoever left while it was on the way does not come back in with it.
    if (_login != login) return const Failed(SessionEndedFailure());
    switch (answer) {
      case Ok(:final value):
        await _keep(value);
        return Ok(value.accessToken);
      case Failed(:final failure):
        if (failure is SessionEndedFailure) await _forget();
        return Failed(failure);
    }
  }

  Future<void> _resume() async => await _enter(await _page.resume());

  Future<Result<bool>> _enter(Result<LoginCode?> page) async {
    final LoginCode code;
    switch (page) {
      case Ok(:final value?):
        code = value;
      case Ok():
        return const Ok(false);
      case Failed(:final failure):
        return Failed(failure);
    }
    switch (await _api.exchange(code)) {
      case Ok(:final value) when value.idToken.nonce == code.nonce:
        await _keep(value);
        return const Ok(true);
      // It came too late, or it is not the answer to what was asked.
      case Ok() || Failed(failure: SessionEndedFailure()):
        return const Failed(SignInFailure());
      case Failed(:final failure):
        return Failed(failure);
    }
  }

  Future<void> _keep(LoginApiModel answer) async {
    final LoginApiModel(:accessToken, :expiresIn, :refreshToken, :idToken) =
        answer;
    final login = _login = _Login(
      refreshToken: refreshToken,
      session: Session(
        name: idToken.name ?? idToken.preferredUsername,
        email: idToken.email,
        worksAtGate: answer.roles.contains(_gate),
      ),
      access: (
        token: accessToken,
        endsAt: _clock.now().add(Duration(seconds: expiresIn)),
      ),
    );
    _session.value = login.session;
    await _write(login);
  }

  Future<void> _forget() async {
    _login = null;
    _session.value = null;
    await _erase();
  }

  Future<_Login?> _read() async {
    try {
      return switch (jsonDecode(await _vault.read(_entry) ?? 'null')) {
        {
              'refreshToken': final String refreshToken,
              'name': final String name,
              'email': final String? email,
            } &&
            final Map<String, Object?> login =>
          _Login(
            refreshToken: refreshToken,
            session: Session(
              name: name,
              email: email,
              // The first versions of the app did not ask.
              worksAtGate: login['worksAtGate'] == true,
            ),
          ),
        _ => null,
      };
    } on Exception catch (error) {
      _log.warning('The login was not read: ${error.runtimeType}');
      return null;
    }
  }

  Future<void> _write(_Login login) async {
    final _Login(:refreshToken, :session) = login;
    try {
      await _vault.write(
        _entry,
        jsonEncode({
          'refreshToken': refreshToken,
          'name': session.name,
          'email': session.email,
          'worksAtGate': session.worksAtGate,
        }),
      );
    } on Exception catch (error) {
      _log.warning('The login was not kept: ${error.runtimeType}');
    }
  }

  Future<void> _erase() async {
    try {
      await _vault.erase(_entry);
    } on Exception catch (error) {
      _log.severe('The login was not erased: ${error.runtimeType}');
    }
  }
}

/// One login, with all that the app has of it in memory.
class _Login({
  required final String refreshToken,
  required final Session session,

  /// A login that came from the safe has none yet.
  final ({String token, DateTime endsAt})? access,
}) {
  /// The only one at a time: whoever comes in the meantime waits for it too.
  Future<Result<String>>? renewal;
}
