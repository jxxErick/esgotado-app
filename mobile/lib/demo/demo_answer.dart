import 'dart:convert';
import 'dart:io';

/// What the server of the demo says to a request, in the format of the API.
class const DemoAnswer(
  final int status, {

  /// Null when there is nothing to say.
  final String? type,
  final Stream<List<int>> body = const Stream.empty(),
}) {
  factory json(
    Map<String, Object?> json, {
    int status = HttpStatus.ok,
    String type = 'application/json',
  }) => DemoAnswer(
    status,
    type: type,
    body: Stream.value(utf8.encode(jsonEncode(json))),
  );

  factory problem(
    int status, {
    required String type,
    required String title,
    required String detail,
    Map<String, Object?> extras = const {},
  }) => DemoAnswer.json(status: status, type: 'application/problem+json', {
    'type': 'urn:soldout:problem:$type',
    'title': title,
    'status': status,
    'detail': detail,
    ...extras,
  });

  factory notFound(String detail) => DemoAnswer.problem(
    HttpStatus.notFound,
    type: 'not-found',
    title: 'Não encontrado',
    detail: detail,
  );

  factory conflict(
    String detail, {
    String type = 'conflict',
    Map<String, Object?> extras = const {},
  }) => DemoAnswer.problem(
    HttpStatus.conflict,
    type: type,
    title: 'Conflito',
    detail: detail,
    extras: extras,
  );
}
