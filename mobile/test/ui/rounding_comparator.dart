import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

/// Compares pictures drawn on different computers, which round in their own
/// ways. On Windows and on Linux, the color of an edge that falls between two
/// pixels came out up to 3 in 255 apart. And a letter is a hair wider in one of
/// them: once Flutter rounds the width of a text up, that may be a whole pixel.
///
/// So the edges may move one pixel to the side, never up or down: a thinner
/// line still shows. A share of the pixels that may differ, the usual way out,
/// would forgive a notch that is gone from the ticket.
class RoundingComparator(super.testFile) extends LocalFileComparator {
  /// In each channel of the color. No eye sees it.
  static const _rounding = 4;
  static const _channels = 4;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final drawn = await _decode(imageBytes);
    final expected = await _decode(await getGoldenBytes(golden));
    if (_isTheSame(drawn, expected)) return true;
    return await super.compare(imageBytes, golden);
  }

  static bool _isTheSame(_Picture one, _Picture other) =>
      one.width == other.width &&
      one.colors.length == other.colors.length &&
      _isWithin(one, other) &&
      _isWithin(other, one);

  /// Whether each pixel has a color between the ones that the [other] has there
  /// and right beside it.
  static bool _isWithin(_Picture one, _Picture other) {
    final (colors, around) = (one.colors, other.colors);
    final row = one.width * _channels;
    for (var i = 0; i < colors.length; i++) {
      final left = i % row < _channels ? i : i - _channels;
      final right = i % row >= row - _channels ? i : i + _channels;
      final lowest = min(around[i], min(around[left], around[right]));
      final highest = max(around[i], max(around[left], around[right]));
      if (colors[i] < lowest - _rounding) return false;
      if (colors[i] > highest + _rounding) return false;
    }
    return true;
  }

  static Future<_Picture> _decode(List<int> png) async {
    final codec = await instantiateImageCodec(Uint8List.fromList(png));
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final width = image.width;
    final pixels = await image.toByteData();
    image.dispose();
    if (pixels == null) throw StateError('A picture with no pixels');
    return (width: width, colors: pixels.buffer.asUint8List());
  }
}

typedef _Picture = ({int width, Uint8List colors});
