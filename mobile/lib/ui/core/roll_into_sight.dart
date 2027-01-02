import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Takes the list to the piece with this key, and leaves it in the middle of
/// the screen. What is whole in sight already stays where it is.
///
/// A list builds only what is close to the screen, so the way to what is not
/// there yet is made one screen at a time.
Future<void> rollIntoSight(GlobalKey piece, ScrollController scroll) async {
  final wasThere = piece.currentContext != null;
  while (scroll.hasClients && piece.currentContext == null) {
    final ScrollPosition(:pixels, :viewportDimension, :maxScrollExtent) =
        scroll.position;
    if (pixels >= maxScrollExtent) return;
    scroll.jumpTo(min(pixels + viewportDimension, maxScrollExtent));
    await WidgetsBinding.instance.endOfFrame;
  }
  final box = piece.currentContext?.findRenderObject();
  if (box == null || !scroll.hasClients) return;
  final viewport = RenderAbstractViewport.of(box);
  double rolledTo(double alignment) =>
      viewport.getOffsetToReveal(box, alignment).offset;
  final ScrollPosition(:pixels, :minScrollExtent, :maxScrollExtent) =
      scroll.position;
  final isWhole = rolledTo(1) <= pixels && pixels <= rolledTo(0);
  if (wasThere && isWhole) return;
  scroll.jumpTo(rolledTo(0.5).clamp(minScrollExtent, maxScrollExtent));
}
