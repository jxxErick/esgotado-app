import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every word and every icon stands out from its paper, by the numbers of WCAG.
///
/// Flutter has a guideline for it, but it looks on the screen for the words of
/// the screen reader, so it never finds the lettering, in capitals; and it
/// measures the gray edges of a thin letter. Here the papers are flat: the
/// color of the letter and the one around it are enough.
class const ReadableText() extends AccessibilityGuideline {
  @override
  String get description => 'Everything written should stand out';

  @override
  Future<Evaluation> evaluate(WidgetTester tester) async {
    final photo = await _Photo.of(tester);
    var result = const Evaluation.pass();
    for (final element in find.byType(RichText).hitTestable().evaluate()) {
      final box = element.renderObject;
      if (box is! RenderParagraph) continue;
      final area = _visibleAreaOf(box);
      final asked = _ratioFor(element, box.text.style);
      for (final color in _colorsOf(box.text)) {
        final found = _contrast(color, photo.paperOf(area, ink: color));
        if (found < asked) {
          result += Evaluation.fail(
            '"${box.text.toPlainText()}" should have a contrast of $asked, '
            'and has ${found.toStringAsFixed(2)}\n',
          );
        }
      }
    }
    return result;
  }

  /// A line at the end of a list may be cut in half, and what comes under it is
  /// not its paper.
  static Rect _visibleAreaOf(RenderBox box) {
    var area = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    RenderObject child = box;
    for (var parent = box.parent; parent != null; parent = parent.parent) {
      if (parent.describeApproximatePaintClip(child) case final clip?) {
        area = area.intersect(
          MatrixUtils.transformRect(parent.getTransformTo(null), clip),
        );
      }
      child = parent;
    }
    return area;
  }

  static double _ratioFor(Element element, TextStyle? style) {
    if (element.findAncestorWidgetOfExactType<Icon>() != null) return 3;
    final size = style?.fontSize ?? 0;
    final isBold = (style?.fontWeight ?? .normal).value >= 700;
    return size >= 24 || isBold && size >= 18.66 ? 3 : 4.5;
  }

  static Set<Color> _colorsOf(InlineSpan text) {
    final colors = <Color>{};
    text.visitChildren((span) {
      if (span.style?.color case final color?) colors.add(color);
      return true;
    });
    return colors;
  }

  static double _contrast(Color one, Color other) {
    final lights = [one.computeLuminance(), other.computeLuminance()];
    return (lights.reduce(max) + 0.05) / (lights.reduce(min) + 0.05);
  }
}

/// The screen as it was painted, a pixel for each dp.
class _Photo(final ByteData _bytes, final int _width, final int _height) {
  static Future<_Photo> of(WidgetTester tester) async {
    final view = tester.binding.renderViews.single;
    final layer = view.debugLayer;
    final photo = await tester.binding.runAsync(() async {
      if (layer is! OffsetLayer) return null;
      final image = await layer.toImage(
        view.paintBounds,
        pixelRatio: 1 / tester.view.devicePixelRatio,
      );
      final bytes = await image.toByteData();
      return bytes == null ? null : _Photo(bytes, image.width, image.height);
    });
    return photo ?? (throw StateError('Nothing was painted'));
  }

  /// The most common color of the [area], besides the letters. When there is no
  /// other, the letters cannot be seen.
  Color paperOf(Rect area, {required Color ink}) {
    final counts = <int, int>{};
    final visible = area.intersect(
      Rect.fromLTWH(0, 0, _width.toDouble(), _height.toDouble()),
    );
    for (var y = visible.top.ceil(); y < visible.bottom.floor(); y++) {
      for (var x = visible.left.ceil(); x < visible.right.floor(); x++) {
        final rgba = _bytes.getUint32((y * _width + x) * 4);
        counts.update(rgba, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    counts.remove((ink.toARGB32() << 8 | 0xff) & 0xffffffff);
    if (counts.isEmpty) return ink;
    final rgba = counts.entries
        .reduce((a, b) => a.value >= b.value ? a : b)
        .key;
    return Color(0xff000000 | rgba >> 8);
  }
}
