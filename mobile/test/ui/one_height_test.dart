import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'one_height.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Up and down from the line, where Windows reads them.
  (int, int) onWindows(ByteData font, {required int table}) =>
      (font.getUint16(table + 74), font.getUint16(table + 76));

  int placeOf(ByteData font, String name) {
    for (var at = 12; ; at += 16) {
      final letters = Uint8List.sublistView(font, at, at + 4);
      if (String.fromCharCodes(letters) == name) return font.getUint32(at + 8);
    }
  }

  test(
    'Windows reads what the phones read, and nothing else changes',
    () async {
      final before = await rootBundle.load(
        'packages/alchemist/assets/fonts/Roboto/Roboto-Regular.ttf',
      );
      final after = withOneHeight(before);
      final table = placeOf(before, 'OS/2');
      final phones = placeOf(before, 'hhea');

      expect(onWindows(before, table: table), (1946, 512));
      expect(onWindows(after, table: table), (1900, 500));
      expect(
        (after.getInt16(phones + 4), after.getInt16(phones + 6)),
        (1900, -500),
      );
      expect([
        for (var i = 0; i < before.lengthInBytes; i++)
          if (before.getUint8(i) != after.getUint8(i)) i - table,
      ], everyElement(inInclusiveRange(74, 77)));
    },
  );
}
