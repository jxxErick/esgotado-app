import 'dart:io';

import 'package:clock/clock.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/domain/models/server_clock.dart';

/// Sets the clock by every answer, the refusals too.
class ServerClockClient({
  required final ServerClock _clock,
  required final http.Client _inner,
}) extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final trip = clock.stopwatch()..start();
    final answer = await _inner.send(request);
    if (_dateOf(answer) case final date?) {
      _clock.learn(date, trip: trip.elapsed);
    }
    return answer;
  }

  static DateTime? _dateOf(http.BaseResponse answer) {
    try {
      return HttpDate.parse(answer.headers[HttpHeaders.dateHeader] ?? '');
    } on HttpException {
      return null;
    }
  }

  @override
  void close() => _inner.close();
}
