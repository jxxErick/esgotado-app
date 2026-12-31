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

Future<void> waitFor(Finder piece) async {
  await waitUntil(
    // Not what it had found before: the app may have died since.
    piece.toString(describeSelf: true),
    () async => piece.evaluate().isNotEmpty,
  );
  // It may be on a page that is still moving.
  await _aMoment();
}

/// With time to spare: the Mac of the CI takes minutes for what a phone does in
/// a second.
Future<void> waitUntil(String what, Future<bool> Function() isThere) async {
  final watch = Stopwatch()..start();
  while (!await isThere()) {
    if (watch.elapsed > _patience) fail('It did not come: $what');
    await _aMoment();
  }
}

Future<void> touch(WidgetTester tester, Finder piece) async {
  await waitFor(piece);
  await tester.ensureVisible(piece);
  await _aMoment();
  await tester.tap(piece);
  await _aMoment();
}

const _patience = Duration(minutes: 2);

Future<void> _aMoment() =>
    Future<void>.delayed(const Duration(milliseconds: 500));
