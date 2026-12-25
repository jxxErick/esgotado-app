import 'dart:convert';

/// The names and the types of a JSON value, without the values: two answers of
/// the same shape can be read by the same code.
String shapeOf(Object? json) => switch (json) {
  final Map<String, Object?> object => '{${_membersOf(object).join(', ')}}',
  final List<Object?> list => '[${_kindsIn(list).join(' | ')}]',
  final String text when _uuid.hasMatch(text) => 'uuid',
  final String text when _instant.hasMatch(text) => 'instant',
  String() => 'text',
  num() => 'number',
  bool() => 'yes or no',
  _ => 'nothing',
};

/// What a live answer told, each thing under its name. The lines that only keep
/// the connection open are left out.
List<Object?> messagesIn(String live) => [
  for (final RegExpMatch(:groups) in _message.allMatches(live))
    if (groups([1, 2]) case [final name?, final data?])
      {name: jsonDecode(data)},
];

List<String> _membersOf(Map<String, Object?> object) => [
  for (final MapEntry(key: name, :value) in object.entries)
    '$name: ${shapeOf(value)}',
]..sort();

List<String> _kindsIn(List<Object?> list) => [
  ...{for (final item in list) shapeOf(item)},
]..sort();

final _message = RegExp(r'^event: ?(.+)\ndata: ?(.+)$', multiLine: true);
final _uuid = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');
final _instant = RegExp(r'^\d{4}-\d\d-\d\dT\d\d:\d\d(:\d\d(\.\d+)?)?Z$');
