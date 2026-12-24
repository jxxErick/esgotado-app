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
  final files = _read(File('coverage/lcov.info'));
  for (final MapEntry(key: name, value: place) in layers.entries) {
    final mine = files.where((file) => file.path.contains(place));
    final lines = mine.fold(0, (sum, file) => sum + file.lines);
    if (lines == 0) continue;
    final tested = mine.fold(0, (sum, file) => sum + file.tested);
    final share = tested / lines;
    final percent = (share * 100).toStringAsFixed(1);
    stdout.writeln('$name: $percent% ($tested of $lines lines)');
    if (share < floor) {
      stderr.writeln('$name is below ${(floor * 100).round()}%');
      exitCode = 1;
    }
  }
}

typedef _Covered = ({String path, int lines, int tested});

/// The records of the file, without the code that build_runner wrote.
List<_Covered> _read(File lcov) {
  final files = <_Covered>[];
  var path = '';
  var lines = 0;
  for (final line in lcov.readAsLinesSync()) {
    switch (line.split(':')) {
      case ['SF', final file]:
        path = file.replaceAll(r'\', '/');
      case ['LF', final count]:
        lines = int.parse(count);
      case ['LH', final count]
          when !path.endsWith('.g.dart') && !path.endsWith('.freezed.dart'):
        files.add((path: path, lines: lines, tested: int.parse(count)));
    }
  }
  return files;
}
