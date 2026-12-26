import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:http/retry.dart';
import 'package:soldout/data/services/http/access_token_source.dart';
import 'package:soldout/data/services/http/authenticated_client.dart';
import 'package:soldout/data/services/http/deadline_client.dart';
import 'package:soldout/data/services/http/server_clock_client.dart';
import 'package:soldout/domain/models/server_clock.dart';

/// The connection of the phone. It opens fast or not at all; what may take long
/// is the answer.
http.Client openNetwork() =>
    IOClient(HttpClient()..connectionTimeout = const Duration(seconds: 5));

/// Each client wraps the next one and does a single thing.
///
/// With [tokens], every request is signed. What is open to anyone goes without:
/// it has no reason to wait for a login, nor to stop when that one is over.
///
/// Every request of the app can be repeated with no harm, except the reading of
/// a ticket at the gate: there it goes with no [retries], and a shorter wait.
http.Client buildClient({
  required http.Client network,
  required ServerClock clock,
  AccessTokenSource? tokens,
  int retries = 2,

  /// When the sales open, a request may wait 30 seconds at the door of the
  /// server. Giving up sooner would only send it to the end of the line.
  Duration answerWithin = const Duration(seconds: 35),
}) {
  final client = RetryClient(
    ServerClockClient(
      clock: clock,
      inner: DeadlineClient(answerWithin: answerWithin, inner: network),
    ),
    retries: retries,
    when: _isBusy,
    whenError: (error, _) => isNetworkError(error),
    retryDelay: (answer, _) => switch (_askedWait(answer)) {
      final asked? => asked + _draw(),
      null => null,
    },
    delay: (retry) => Duration(seconds: retry + 1) + _draw(),
  );
  return tokens == null
      ? client
      : AuthenticatedClient(tokens: tokens, inner: client);
}

/// The server is full, and the wait it asks for is one that a person bears.
bool _isBusy(http.BaseResponse answer) =>
    const {429, 503}.contains(answer.statusCode) &&
    (_askedWait(answer) ?? Duration.zero) <= const Duration(seconds: 30);

Duration? _askedWait(http.BaseResponse answer) {
  final seconds = int.tryParse(
    answer.headers[HttpHeaders.retryAfterHeader] ?? '',
  );
  return seconds == null ? null : Duration(seconds: seconds);
}

final _random = Random();

/// Up to a second more, so that the phones do not all come back at once.
Duration _draw() => Duration(milliseconds: _random.nextInt(1000));
