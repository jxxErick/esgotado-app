import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:soldout/data/models/seats_changed_api_model.dart';
import 'package:soldout/data/services/http/deadline_client.dart';

/// The seats of an event as they change. The server tells through server-sent
/// events, one message each time.
class SeatStreamService({
  required final http.Client _http,
  required final Uri _siteUrl,
}) {
  static final _log = Logger('SeatStreamService');

  /// Completes with the stream when the server takes the watcher in: from then
  /// on no change is missed. Completes with nothing when it does not.
  ///
  /// The stream ends when the connection does, for whatever reason, and the
  /// connection does when [until] completes.
  Future<Stream<SeatsChangedApiModel>?> open(
    String eventId, {
    required Future<void> until,
  }) async {
    final request =
        http.AbortableRequest(
            'GET',
            _siteUrl.replace(path: '/api/booking/events/$eventId/seats/stream'),
            abortTrigger: until,
          )
          ..headers[HttpHeaders.acceptHeader] = 'text/event-stream'
          ..followRedirects = false;
    try {
      final answer = await _http.send(request);
      if (answer.statusCode == HttpStatus.ok) return _messagesOf(answer);
      await answer.stream.drain<void>();
    } on Exception catch (error) {
      if (!isNetworkError(error)) rethrow;
    }
    return null;
  }

  static Stream<SeatsChangedApiModel> _messagesOf(
    http.StreamedResponse answer,
  ) => answer.stream
      // The connection may fall in the middle of a letter.
      .transform(const Utf8Decoder(allowMalformed: true))
      .transform(const LineSplitter())
      .transform(_joinedByMessage())
      .transform(StreamTransformer.fromHandlers(handleError: _endQuietly));

  /// Lines become messages: an empty line ends each one. The ones that start
  /// with a colon only say that the server is still there.
  static StreamTransformer<String, SeatsChangedApiModel> _joinedByMessage() {
    var event = '';
    final data = <String>[];
    return StreamTransformer.fromHandlers(
      handleData: (line, messages) {
        if (line.isNotEmpty) {
          final (:field, :value) = _split(line);
          if (field == 'event') event = value;
          if (field == 'data') data.add(value);
          return;
        }
        if (event == 'seats-changed') {
          if (_read(data.join('\n')) case final message?) messages.add(message);
        }
        event = '';
        data.clear();
      },
    );
  }

  static ({String field, String value}) _split(String line) {
    final colon = line.indexOf(':');
    if (colon < 0) return (field: line, value: '');
    final value = line.substring(colon + 1);
    return (
      field: line.substring(0, colon),
      value: value.startsWith(' ') ? value.substring(1) : value,
    );
  }

  static SeatsChangedApiModel? _read(String data) {
    try {
      if (jsonDecode(data) case final Map<String, Object?> json) {
        return SeatsChangedApiModel.fromJson(json);
      }
    } on Exception catch (error) {
      _log.severe('A message of the seats made no sense: ${error.runtimeType}');
    }
    return null;
  }

  static void _endQuietly(
    Object error,
    StackTrace trace,
    EventSink<SeatsChangedApiModel> messages,
  ) {
    if (isNetworkError(error)) {
      messages.close();
    } else {
      messages.addError(error, trace);
    }
  }
}
