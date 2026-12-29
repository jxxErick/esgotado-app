import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';

/// As if the app had just been installed: no login, no purchase, no list.
Future<void> cleanPhone() async {
  final folder = await getApplicationSupportDirectory();
  await for (final it in folder.list()) {
    await it.delete(recursive: true);
  }
}

/// All that the app had in memory is gone, as when the system closes it.
Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await _aMoment();
}

/// By the name that a screen reader says.
Finder named(String name) => find.bySemanticsLabel(RegExp('^$name'));

/// With time to spare: the Mac of the CI takes minutes for what a phone does in
/// a second.
Future<void> waitFor(Finder piece) async {
  final watch = Stopwatch()..start();
  while (piece.evaluate().isEmpty) {
    if (watch.elapsed > _patience) fail('It did not come: $piece');
    await _aMoment();
  }
  // It may be on a page that is still moving.
  await _aMoment();
}

Future<void> touch(WidgetTester tester, Finder piece) async {
  await waitFor(piece);
  await tester.ensureVisible(piece);
  await _aMoment();
  await tester.tap(piece);
  await _aMoment();
}

/// Whoever runs the journey from outside sees this line, and has the time to
/// take a picture (scripts/run-mobile-journeys.mjs).
Future<void> photo(String name) async {
  debugPrint('photo: $name');
  await Future<void>.delayed(const Duration(seconds: 4));
}

const _patience = Duration(minutes: 2);

Future<void> _aMoment() =>
    Future<void>.delayed(const Duration(milliseconds: 500));
