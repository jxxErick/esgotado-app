import 'dart:math';

/// A line of a poster, and the size of its letter.
typedef PosterLine = ({String words, double size});

/// Finds the break and the size that make a title fill the width of its paper
/// (the Poster Rule of DESIGN.md).
class const PosterLines({
  required final double width,

  /// How wide a line is with a letter of 1 px.
  required final double Function(String line) widthOf,

  /// And how much of the page it takes, from top to bottom.
  required final double Function(String line) heightOf,
}) {
  static const _mostLines = 3;

  /// Below this, a title is not a poster anymore.
  static const smallest = 28.0;

  /// For a list: one size for all the lines, and as few of them as it takes to
  /// have a letter of 44. Null when the title is too long.
  List<PosterLine>? even(String title, {double largest = 58}) {
    const comfortable = 44.0;
    List<PosterLine>? best;
    var size = 0.0;
    for (final lines in _bestBreaks(title)) {
      final fits = lines.map((line) => line.size).reduce(min);
      if (fits <= size) continue;
      best = lines;
      size = fits;
      if (size >= comfortable) break;
    }
    if (best == null || size < smallest) return null;
    return [
      for (final line in best) (words: line.words, size: min(size, largest)),
    ];
  }

  /// For a page: every line fills the width, and there are as many of them as
  /// the [height] allows. Null when the title is too long.
  List<PosterLine>? filled(
    String title, {
    required double height,
    double largest = 260,
  }) {
    List<PosterLine>? best;
    for (final lines in _bestBreaks(title)) {
      final poster = <PosterLine>[
        for (final (:words, :size) in lines)
          (
            words: words,
            size: [size, largest, height / heightOf(words)].reduce(min),
          ),
      ];
      if (poster.any((line) => line.size < smallest)) continue;
      final total = poster
          .map((line) => line.size * heightOf(line.words))
          .reduce((sum, height) => sum + height);
      if (best != null && total > height) break;
      best = poster;
    }
    return best;
  }

  /// The best way of splitting the title in one line, in two and in three.
  Iterable<List<PosterLine>> _bestBreaks(String title) sync* {
    final words = title.split(' ');
    final widthOfLine = _measure(words);
    for (var count = 1; count <= min(_mostLines, words.length); count++) {
      final all = [
        for (final lines in _breaks(count, words))
          [for (final line in lines) width / widthOfLine(line)],
      ];
      final best = _breaks(count, words).elementAt(_bestOf(all));
      // Now for real: a word gets a little closer to the one beside it.
      yield [
        for (final line in best) (words: line, size: width / widthOf(line)),
      ];
    }
  }

  /// The break with the largest small letter. In a near tie, the one that makes
  /// the taller poster.
  static int _bestOf(List<List<double>> sizesOfBreaks) {
    const nearly = 0.93;
    final smallests = [for (final sizes in sizesOfBreaks) sizes.reduce(min)];
    final asked = smallests.reduce(max) * nearly;
    var best = 0;
    var tallest = 0.0;
    for (final (index, sizes) in sizesOfBreaks.indexed) {
      final total = sizes.reduce((sum, size) => sum + size);
      if (smallests[index] < asked || total <= tallest) continue;
      best = index;
      tallest = total;
    }
    return best;
  }

  /// Measures each word only once, however many breaks it is in.
  double Function(String line) _measure(List<String> words) {
    final space = widthOf('N N') - widthOf('NN');
    final widths = {for (final word in words) word: widthOf(word)};
    return (line) {
      final inLine = [for (final word in line.split(' ')) widths[word] ?? 0];
      return inLine.reduce((sum, width) => sum + width) +
          space * (inLine.length - 1);
    };
  }

  /// Every way of splitting the [words] in that many lines.
  static Iterable<List<String>> _breaks(int lines, List<String> words) sync* {
    if (lines == 1) {
      yield [words.join(' ')];
      return;
    }
    for (var first = 1; first <= words.length - lines + 1; first++) {
      final line = words.take(first).join(' ');
      for (final rest in _breaks(lines - 1, words.sublist(first))) {
        yield [line, ...rest];
      }
    }
  }
}
