import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';

/// The foot of a poster: the day at one end, and the hour at the other.
class const PosterDate(
  final DateTime startsAt, {
  required final DateTime now,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: startsAt.whenWords(now: now),
    excludeSemantics: true,
    child: Wrap(
      alignment: .spaceBetween,
      children: [
        for (final words in [
          startsAt.shortDayWords(now: now),
          startsAt.hourWords,
        ])
          Lettering(words, style: AppText.posterDate),
      ],
    ),
  );
}
