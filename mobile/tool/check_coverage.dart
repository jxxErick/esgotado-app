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

    final lines = [
      for (final path in files) ..._whatRan(path, report[path] ?? const {}),
    ];
    final tested = lines.where((ran) => ran).length;
    final share = lines.isEmpty ? 0.0 : tested / lines.length;
    final percent = (share * 100).toStringAsFixed(1);
    stdout.writeln('$name: $percent% ($tested of ${lines.length} lines)');
    if (share < floor) _fail('$name is below ${(floor * 100).round()}%');
  }
}

void _fail(String reason) {
  stderr.writeln(reason);
  exitCode = 1;
}

/// How many times each line of each file ran. A file with nothing to run is not
/// in the report.
Map<String, Map<int, int>> _read(File lcov) {
  final report = <String, Map<int, int>>{};
  var path = '';
  for (final line in lcov.readAsLinesSync()) {
    switch (line.split(RegExp('[:,]'))) {
      case ['SF', final file]:
        path = file.replaceAll(r'\', '/');
      case ['DA', final number, final times]:
        (report[path] ??= {})[int.parse(number)] = int.parse(times);
    }
  }
  return report;
}

/// Whether each line that can run did. The constructor of a constant is left
/// out: the compiler is the one that calls it, and the report has it as run or
/// not depending on which test was compiled first.
Iterable<bool> _whatRan(String path, Map<int, int> times) {
  final source = File(path).readAsLinesSync();
  return times.entries
      .where((line) => !_makesConstants.hasMatch(source[line.key - 1]))
      .map((line) => line.value > 0);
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
final _makesConstants = RegExp(r'^enum\b|\bclass const\b|^\s*const\b');
final _generated = RegExp(r'\.(?:g|freezed)\.dart$');
