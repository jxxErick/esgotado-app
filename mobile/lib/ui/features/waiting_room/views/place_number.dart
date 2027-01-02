import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/ui/core/place_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';
import 'package:soldout/ui/features/waiting_room/views/line_progress.dart';

/// The place of the person, as wide as the paper, and how the line goes.
class const PlaceNumber({required final PlaceInLine place, super.key})
    extends StatelessWidget {
  static const _largest = 170.0;
  static const _near = 'Falta pouco';

  @override
  Widget build(BuildContext context) {
    final support = AppText.supportOf(context);
    // So close, the places go by faster than a voice can tell them. The ones
    // that piled up would still be read out after the turn came.
    final isNear = place.isNearAt(place.heardAt);
    return SaidOnce(
      // The place only changes when a whole batch goes in.
      news: isNear ? _near : place.position,
      opening: isNear ? _near : null,
      isSaidAtFirst: true,
      child: Semantics(
        label: [
          place.spokenPosition,
          place.aheadWords,
          if (place.moved > 0) place.movedWords,
        ].join('. '),
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: .stretch,
          spacing: AppSpacing.md,
          children: [
            const Text('Você é o'),
            FittedBox(
              fit: .scaleDown,
              alignment: .centerLeft,
              child: Text(
                place.ordinal,
                // It is as large as it can be: the size that the reader chose
                // has no say.
                textScaler: .noScaling,
                style: AppText.poster.copyWith(fontSize: _largest, height: 0.8),
              ),
            ),
            const Text('da fila'),
            LineProgress(place.progress),
            Wrap(
              alignment: .spaceBetween,
              spacing: AppSpacing.md,
              children: [
                Text(place.aheadWords, style: AppText.bodyOf(context)),
                if (place.moved > 0) Text(place.movedWords, style: support),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
