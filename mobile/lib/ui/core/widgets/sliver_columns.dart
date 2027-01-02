import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/even_line.dart';

/// A long list in as many columns as fit: one, on a phone in the hand.
class const SliverColumns({
  required final int count,
  required final IndexedWidgetBuilder builder,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, room) {
      final columns = EvenLine.columnsIn(room.crossAxisExtent, context);
      return SliverList.separated(
        itemCount: (count / columns).ceil(),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, line) {
          final first = line * columns;
          return EvenLine(
            columns: columns,
            children: [
              for (var i = first; i < first + columns && i < count; i++)
                builder(context, i),
            ],
          );
        },
      );
    },
  );
}
