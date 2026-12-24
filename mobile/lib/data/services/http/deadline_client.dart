import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

/// No answer, for whatever reason: it may be the phone, the way or the server.
bool isNetworkError(Object error) =>
    error is TimeoutException ||
    error is http.ClientException ||
    error is IOException;

/// Gives up on an answer that does not come, and closes its connection.
class DeadlineClient({
  required final http.Client _inner,

  /// Counts up to the first sign of an answer, not to the end of it.
  required final Duration _answerWithin,

  /// The longest silence in the middle of an answer. The live map is one that
  /// never ends, but the server says something every 15 seconds.
  final Duration _silence = const Duration(seconds: 40),
}) extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final gaveUp = Completer<void>();
    final http.StreamedResponse answer;
    try {
      answer = await _inner
          .send(_abortable(request, gaveUp.future))
          .timeout(_answerWithin);
    } on TimeoutException {
      gaveUp.complete();
      rethrow;
    }
    return http.StreamedResponse(
      answer.stream.timeout(_silence),
      answer.statusCode,
      contentLength: answer.contentLength,
      request: answer.request,
      headers: answer.headers,
      isRedirect: answer.isRedirect,
      persistentConnection: answer.persistentConnection,
      reasonPhrase: answer.reasonPhrase,
    );
  }

  static http.BaseRequest _abortable(
    http.BaseRequest request,
    Future<void> gaveUp,
  ) {
    final copy =
        http.AbortableStreamedRequest(
            request.method,
            request.url,
            abortTrigger: Future.any([
              gaveUp,
              if (request case http.Abortable(:final abortTrigger?))
                abortTrigger,
            ]),
          )
          ..headers.addAll(request.headers)
          ..contentLength = request.contentLength
          ..followRedirects = request.followRedirects;
    request.finalize().listen(
      copy.sink.add,
      onError: copy.sink.addError,
      onDone: copy.sink.close,
      cancelOnError: true,
    );
    return copy;
  }

  @override
  void close() => _inner.close();
}
