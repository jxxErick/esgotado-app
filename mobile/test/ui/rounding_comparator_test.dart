import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'rounding_comparator.dart';

void main() {
  const block = Rect.fromLTWH(4, 3, 8, 4);
  final golden = Uri.parse('piece.png');
  late Directory home;
  late RoundingComparator comparator;

  /// A white sheet with a block on it, like the ones in the place of a text.
  Future<Uint8List> draw(
    Rect block, {
    Color color = const Color(0xFF9B5B00),
    int width = 20,
  }) async {
    final recorder = PictureRecorder();
    Canvas(recorder)
      ..drawColor(const Color(0xFFFFFFFF), BlendMode.src)
      ..drawRect(block, Paint()..color = color);
    final image = await recorder.endRecording().toImage(width, 10);
    final png = await image.toByteData(format: ImageByteFormat.png);
    image.dispose();
    return png?.buffer.asUint8List() ?? fail('It could not be drawn');
  }

  setUp(() async {
    home = Directory.systemTemp.createTempSync('rounding_comparator');
    comparator = RoundingComparator(home.uri.resolve('piece_test.dart'));
    await comparator.update(golden, await draw(block));
  });
  tearDown(() => home.deleteSync(recursive: true));

  for (final (what, drawing) in [
    (
      'a color rounded in another way',
      () => draw(block, color: const Color(0xFF9F5700)),
    ),
    ('a text one pixel wider', () => draw(const .fromLTWH(4, 3, 9, 4))),
    ('the same, in the middle', () => draw(const .fromLTWH(3.5, 3, 9, 4))),
    ('what a wider text pushed away', () => draw(const .fromLTWH(5, 3, 8, 4))),
  ]) {
    test('takes $what', () async {
      expect(await comparator.compare(await drawing(), golden), isTrue);
    });
  }

  for (final (what, drawing) in [
    ('a color of its own', () => draw(block, color: const Color(0xFFA05B00))),
    ('two pixels to the side', () => draw(const .fromLTWH(6, 3, 8, 4))),
    ('a tenth of a pixel lower', () => draw(const .fromLTWH(4, 3.1, 8, 4))),
    ('a tenth of a pixel thinner', () => draw(const .fromLTWH(4, 3, 8, 3.9))),
    ('a line in the place of a block', () => draw(const .fromLTWH(4, 3, 1, 4))),
    ('a sheet with nothing on it', () => draw(.zero)),
    ('another size', () => draw(block, width: 21)),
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
