import 'dart:io';

/// The floor of docs/mobile/04-code-standards.md, section 6. After a
/// `flutter test --coverage`:
///
///     fvm dart run tool/check_coverage.dart
const floor = 0.8;

/// Where the rules live. The screens have tests of another kind.
const layers = {
  'data': 'lib/data/',
  'domain': 'lib/domain/',
  'view models': '/view_models/',
};

void main() {
  final report = _read(File('coverage/lcov.info'));
  final opened = _openedByTests();
  final written = _dartFiles('lib').where((path) => !_generated.hasMatch(path));
  for (final MapEntry(key: name, value: place) in layers.entries) {
    final files = written.where((path) => path.contains(place)).toList();
    if (files.isEmpty) continue;

    files
        .where((path) => !opened.contains(path))
        .forEach((path) => _fail('no test opens $path'));

    final counts = files.map((path) => report[path]).nonNulls;
    final lines = counts.fold(0, (sum, count) => sum + count.lines);
    final tested = counts.fold(0, (sum, count) => sum + count.tested);
    final share = lines == 0 ? 0.0 : tested / lines;
    final percent = (share * 100).toStringAsFixed(1);
    stdout.writeln('$name: $percent% ($tested of $lines lines)');
    if (share < floor) _fail('$name is below ${(floor * 100).round()}%');
  }
}

void _fail(String reason) {
  stderr.writeln(reason);
  exitCode = 1;
}

/// The lines of each file that can run, and the ones that ran. A file with
/// nothing to run is not in the report.
Map<String, ({int lines, int tested})> _read(File lcov) {
  final report = <String, ({int lines, int tested})>{};
  var path = '';
  var lines = 0;
  for (final line in lcov.readAsLinesSync()) {
    switch (line.split(':')) {
      case ['SF', final file]:
        path = file.replaceAll(r'\', '/');
      case ['LF', final count]:
        lines = int.parse(count);
      case ['LH', final count]:
        report[path] = (lines: lines, tested: int.parse(count));
    }
  }
  return report;
}

/// What the tests open, by themselves or through what they open. The report is
/// silent about any other file, as if it had nothing to run.
Set<String> _openedByTests() {
  final opened = <String>{};
  final waiting = [
    for (final path in _dartFiles('test'))
      if (path.endsWith('_test.dart')) path,
  ];
  while (waiting.isNotEmpty) {
    final path = waiting.removeLast();
    if (opened.add(path)) waiting.addAll(_openedBy(path));
  }
  return opened;
}

Iterable<String> _openedBy(String path) => _directive
    .allMatches(File(path).readAsStringSync())
    .map((match) => (match[1] ?? '').replaceFirst(_self, '/lib/'))
    .map(Uri.parse('/$path').resolve)
    .where((target) => !target.hasScheme)
    .map((target) => target.path.substring(1));

Iterable<String> _dartFiles(String folder) =>
    Directory(folder)
        .listSync(recursive: true)
        .map((entry) => entry.path.replaceAll(r'\', '/'))
        .where((path) => path.endsWith('.dart'));

const _self = 'package:soldout/';
final _directive = RegExp(
  r"^(?:import|export|part)\s+'([^']+)'",
  multiLine: true,
);
final _generated = RegExp(r'\.(?:g|freezed)\.dart$');
