import 'dart:convert';
import 'dart:io';

/// What the server of the demo says to a request, in the format of the API.
class const DemoAnswer(
  final int status, {

  /// Null when there is nothing to say.
  final String? type,
  final Stream<List<int>> body = const Stream.empty(),

  /// It does not get to the phone: the connection drops on the way back.
  final bool isLost = false,
}) {
  /// An object, or a list of them.
  factory json(
    Object json, {
    int status = HttpStatus.ok,
    String type = 'application/json',
    bool isLost = false,
  }) => DemoAnswer(
    status,
    type: type,
    body: Stream.value(utf8.encode(jsonEncode(json))),
    isLost: isLost,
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

  factory refused() => DemoAnswer.problem(
    HttpStatus.badRequest,
    type: 'bad-request',
    title: 'Dados inválidos',
    detail: 'Confira os dados enviados.',
  );

  /// A rule of the business that the request goes against.
  factory broken(String detail) => DemoAnswer.problem(
    HttpStatus.unprocessableEntity,
    type: 'business-rule',
    title: 'Não foi possível concluir',
    detail: detail,
  );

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
