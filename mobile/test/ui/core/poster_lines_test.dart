import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/core/poster_lines.dart';

void main() {
  /// In this font every letter is half as wide as it is tall, and so is the
  /// space. The numbers of the tests come from there.
  PosterLines onPaperOf(double width) => PosterLines(
    width: width,
    widthOf: (line) => line.length / 2,
    heightOf: (_) => 1,
  );

  List<String>? wordsOf(List<PosterLine>? lines) =>
      lines?.map((line) => line.words).toList();
  List<double>? sizesOf(List<PosterLine>? lines) =>
      lines?.map((line) => line.size).toList();

  group('in a list', () {
    test('a short title takes one line', () {
      final lines = onPaperOf(220).even('RISO SOLTO');

      expect(wordsOf(lines), ['RISO SOLTO']);
      expect(sizesOf(lines), [44]);
    });

    test('takes another line before the letter gets small', () {
      final lines = onPaperOf(218).even('RISO SOLTO');

      expect(wordsOf(lines), ['RISO', 'SOLTO']);
    });

    test('the letter does not grow forever, and is the same in all lines', () {
      expect(sizesOf(onPaperOf(218).even('RISO SOLTO')), [58, 58]);
      expect(sizesOf(onPaperOf(218).even('U2')), [58]);
    });

    test('a title of many words gets small only in the third line', () {
      final lines = onPaperOf(200).even('FESTIVAL DE INVERNO DO SERTAO');

      expect(lines, hasLength(3));
      expect(sizesOf(lines), everyElement(40));
    });

    test('one too long for that is not a poster', () {
      expect(onPaperOf(220).even(List.filled(9, 'FESTIVAL').join(' ')), isNull);
      expect(onPaperOf(220).even('PARALELEPIPEDOS'), isNotNull);
      expect(onPaperOf(220).even('INCONSTITUCIONALIDADE'), isNull);
    });
  });

  group('on a page', () {
    test('every line fills the width', () {
      final lines = onPaperOf(320).filled('RISO SOLTO', height: 320);

      expect(wordsOf(lines), ['RISO', 'SOLTO']);
      expect(sizesOf(lines), [160, 128]);
    });

    test('the smallest line is as large as it can be', () {
      final lines = onPaperOf(320).filled('PALHACO DE FOLGA', height: 320);

      expect(wordsOf(lines), ['PALHACO', 'DE FOLGA']);
    });

    test('between two breaks nearly as good, the taller one wins', () {
      final (long, short) = ('A' * 14, 'C' * 13);

      final lines = onPaperOf(320).filled('$long BB $short', height: 320);

      expect(wordsOf(lines), ['$long BB', short]);
    });

    test('takes as many lines as the height allows', () {
      const title = 'BAILE DO MENINO DEUS';

      expect(wordsOf(onPaperOf(320).filled(title, height: 400)), [
        'BAILE DO',
        'MENINO',
        'DEUS',
      ]);
      expect(onPaperOf(320).filled(title, height: 320), hasLength(2));
      expect(onPaperOf(320).filled(title, height: 100), hasLength(1));
    });

    test('a line alone is not taller than the page either', () {
      expect(sizesOf(onPaperOf(320).filled('U2', height: 320)), [260]);
      expect(sizesOf(onPaperOf(320).filled('U2', height: 180)), [180]);
    });

    test('no short word gets a line of its own, larger than all', () {
      final lines = onPaperOf(320).filled('A MOCA DO FAROL', height: 320);

      expect(wordsOf(lines), ['A MOCA', 'DO FAROL']);
    });

    test('one too long for three lines is not a poster', () {
      final title = List.filled(9, 'FESTIVAL').join(' ');

      expect(onPaperOf(320).filled(title, height: 320), isNull);
    });
  });
}
