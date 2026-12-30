import 'dart:io';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Where the pictures of a journey go: whoever runs it from outside keeps them
/// (scripts/run-mobile-journeys.mjs). With nobody there, none is taken, and the
/// journey is the same.
const _photographer = String.fromEnvironment('PHOTOGRAPHER');

/// A picture of what the app draws, at this very moment.
Future<void> photo(WidgetTester tester, String name) async {
  if (_photographer.isEmpty) return;
  // Only right after a frame is everything drawn.
  await tester.binding.endOfFrame;
  final image = await captureImage(tester.element(find.byType(WidgetsApp)));
  final picture = await image.toByteData(format: ImageByteFormat.png);
  image.dispose();
  await _send(name, picture?.buffer.asUint8List() ?? const []);
}

/// A picture of the whole screen, for what belongs to the system. The app does
/// not see it, so the photographer takes it, and this waits until it is taken.
Future<void> photoOfScreen(String name) async {
  if (_photographer.isEmpty) return;
  await _send(name, const []);
}

Future<void> _send(String name, List<int> picture) async {
  final response = await http.post(
    Uri.parse('$_photographer/$name'),
    body: picture,
  );
  expect(response.statusCode, HttpStatus.ok, reason: 'no picture of $name');
}
