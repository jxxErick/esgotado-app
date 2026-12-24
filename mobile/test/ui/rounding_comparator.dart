import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

/// Compares pictures drawn on different computers. Where the edge of a shape
/// falls between two pixels, each system rounds their color in its own way: on
/// Windows and on Linux, the same badge came out up to 3 in 255 apart.
///
/// A share of the pixels that may differ, the usual way out, would forgive a
/// notch that is gone from the ticket.
class RoundingComparator(super.testFile) extends LocalFileComparator {
  /// In each channel of the color. No eye sees it.
  static const _rounding = 4;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final drawn = await _decode(imageBytes);
    final expected = await _decode(await getGoldenBytes(golden));
    if (_isTheSame(drawn, expected)) return true;
    return await super.compare(imageBytes, golden);
  }

  static bool _isTheSame(_Picture one, _Picture other) {
    final (a, b) = (one.channels, other.channels);
    if (one.width != other.width || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).abs() > _rounding) return false;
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
    return (width: width, channels: pixels.buffer.asUint8List());
  }
}

typedef _Picture = ({int width, Uint8List channels});
