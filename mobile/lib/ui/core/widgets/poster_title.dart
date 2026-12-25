import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/poster_lines.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';

/// The title of an event, as large as its paper lets it be, and never cut.
class const PosterTitle(
  final String title, {

  /// On a page each line has a size of its own, and fills the width. In a list
  /// they all have the same.
  final bool isPage = false,
  super.key,
}) extends StatelessWidget {
  /// A larger letter gives a better measure.
  static const _sample = 100.0;

  /// The lines are so close that an accent or a cedilla would touch the next
  /// one. This is the room that it asks for, by the size of its letter.
  static const _mark = 0.12;
  static final _accent = RegExp('[ÁÀÂÃÉÊÍÓÔÕÚÜ]');
  static final _cedilla = RegExp('[ÇQ]');

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final words = title.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
      final width = room.maxWidth;
      final poster = PosterLines(
        width: width,
        widthOf: _widthOf,
        heightOf: _heightOf,
      );
      // Never taller than wide, nor more than half of the screen.
      final height = min(width, MediaQuery.sizeOf(context).height / 2);
      final lines = isPage
          ? poster.filled(words, height: height)
          : poster.even(words);
      if (lines == null) return _tooLong();
      return Semantics(
        container: true,
        header: true,
        label: title,
        excludeSemantics: true,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          children: [for (final line in lines) _line(line)],
        ),
      );
    },
  );

  static Widget _line(PosterLine line) => Padding(
    padding: .only(
      top: _accent.hasMatch(line.words) ? line.size * _mark : 0,
      bottom: _cedilla.hasMatch(line.words) ? line.size * _mark : 0,
    ),
    child: Text(
      line.words,
      maxLines: 1,
      softWrap: false,
      overflow: .visible,
      // It is as large as it can be: the size that the reader chose has no say.
      textScaler: .noScaling,
      style: AppText.poster.copyWith(fontSize: line.size),
    ),
  );

  Widget _tooLong() => Lettering(
    title,
    style: AppText.poster.copyWith(fontSize: PosterLines.smallest, height: 1),
    isTitle: true,
  );

  static double _heightOf(String line) =>
      (AppText.poster.height ?? 1) +
      (_accent.hasMatch(line) ? _mark : 0) +
      (_cedilla.hasMatch(line) ? _mark : 0);

  static double _widthOf(String line) {
    final painter = TextPainter(
      text: TextSpan(
        text: line,
        style: AppText.poster.copyWith(fontSize: _sample),
      ),
      textDirection: .ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width / _sample;
  }
}
