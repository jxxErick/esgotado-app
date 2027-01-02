import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';

/// A line of a list with [columns]. All the pieces have the same width, and are
/// as tall as the tallest of them.
///
/// Flutter's own way to do it asks each piece how tall it would be before the
/// layout, and the title of a poster only knows it after.
class const EvenLine({
  /// The last line may have less pieces than this, and they do not grow.
  required final int columns,
  required super.children,
  super.key,
}) extends MultiChildRenderObjectWidget {
  /// A ticket narrower than this has no room for its title.
  static const _least = 300.0;

  /// How many pieces fit in this [width], with the letters of the reader.
  static int columnsIn(double width, BuildContext context) {
    final least = _least * AppText.scaleOf(context);
    return max(1, (width + AppSpacing.md) ~/ (least + AppSpacing.md));
  }

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEvenLine(columns);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    if (renderObject case final _RenderEvenLine line) line.columns = columns;
  }
}

class _Place extends ContainerBoxParentData<RenderBox>;

class _RenderEvenLine(var int _columns)
    extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Place>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Place> {
  int get columns => _columns;

  set columns(int value) {
    if (value == _columns) return;
    _columns = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Place) child.parentData = _Place();
  }

  @override
  void performLayout() {
    final gaps = AppSpacing.md * (_columns - 1);
    final width = (constraints.maxWidth - gaps) / _columns;
    final pieces = getChildrenAsList();
    var height = 0.0;
    for (final piece in pieces) {
      piece.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      height = max(height, piece.size.height);
    }
    for (final (index, piece) in pieces.indexed) {
      if (piece.size.height < height) {
        piece.layout(
          BoxConstraints.tight(Size(width, height)),
          parentUsesSize: true,
        );
      }
      if (piece.parentData case final _Place place) {
        place.offset = Offset(index * (width + AppSpacing.md), 0);
      }
    }
    size = constraints.constrain(Size(constraints.maxWidth, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
