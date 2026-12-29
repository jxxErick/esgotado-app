import 'dart:convert';
import 'dart:io';

/// What the server of the demo knows of the person, for when the app closes. A
/// real one would be somewhere else, and would not close with it.
class DemoMemory(final File _file) {
  var _last = '';

  /// Null when there is none, or none that can be read.
  Map<String, Object?>? read() {
    if (!_file.existsSync()) return null;
    try {
      return switch (jsonDecode(_last = _file.readAsStringSync())) {
        final Map<String, Object?> memory => memory,
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  /// Done before anybody hears that it is done.
  void write(Map<String, Object?> memory) {
    final now = jsonEncode(memory);
    if (now != _last) _file.writeAsStringSync(_last = now, flush: true);
  }
}
