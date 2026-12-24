import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'rounding_comparator.dart';

void main() {
  final golden = Uri.parse('piece.png');
  late Directory home;
  late RoundingComparator comparator;

  /// A white sheet with a line one pixel wide.
  Future<Uint8List> draw({
    Color line = const Color(0xFF9B5B00),
    double at = 4,
    int width = 20,
  }) async {
    final recorder = PictureRecorder();
    Canvas(recorder)
      ..drawColor(const Color(0xFFFFFFFF), BlendMode.src)
      ..drawRect(Rect.fromLTWH(at, 0, 1, 10), Paint()..color = line);
    final image = await recorder.endRecording().toImage(width, 10);
    final png = await image.toByteData(format: ImageByteFormat.png);
    image.dispose();
    return png?.buffer.asUint8List() ?? fail('It could not be drawn');
  }

  setUp(() async {
    home = Directory.systemTemp.createTempSync('rounding_comparator');
    comparator = RoundingComparator(home.uri.resolve('piece_test.dart'));
    await comparator.update(golden, await draw());
  });
  tearDown(() => home.deleteSync(recursive: true));

  test('takes a color that was rounded in another way', () async {
    final rounded = await draw(line: const Color(0xFF9F5700));

    expect(await comparator.compare(rounded, golden), isTrue);
  });

  for (final (what, drawing) in [
    ('a color of its own', () => draw(line: const Color(0xFFA05B00))),
    ('a line half a pixel away', () => draw(at: 4.5)),
    ('another size', () => draw(width: 21)),
  ]) {
    test('refuses $what, and keeps the pictures', () async {
      await expectLater(
        comparator.compare(await drawing(), golden),
        throwsFlutterError,
      );

      expect(
        File.fromUri(home.uri.resolve('failures/piece_testImage.png')),
        isA<File>().having((it) => it.existsSync(), 'exists', isTrue),
      );
    });
  }
}
