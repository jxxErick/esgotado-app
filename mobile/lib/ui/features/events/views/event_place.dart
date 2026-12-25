import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/link_button.dart';
import 'package:soldout/ui/features/events/views/event_words.dart';

/// Where it is, and how to get there.
class const EventPlace({
  required final EventDetails event,
  required final VoidCallback onSeeOnMap,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final place = MergeSemantics(
      child: Column(
        crossAxisAlignment: .start,
        children: [
          Text(event.venueName, style: AppText.bodyOf(context).strong),
          Text(event.addressLine, style: AppText.supportOf(context)),
        ],
      ),
    );
    final link = LinkButton(label: 'Ver no mapa', onPressed: onSeeOnMap);
    if (AppText.isLargeOf(context)) {
      return Column(crossAxisAlignment: .start, children: [place, link]);
    }
    return Row(
      crossAxisAlignment: .start,
      spacing: AppSpacing.md,
      children: [
        Expanded(child: place),
        link,
      ],
    );
  }
}
