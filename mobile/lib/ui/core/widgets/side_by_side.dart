import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';

/// Buttons of the same size in one line or, when their words would not fit in
/// it, one above the other.
class const SideBySide({required final List<Widget> children, super.key})
    extends StatelessWidget {
  /// Two words in each button, with the letter in its own size.
  static const _least = 145.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final least = _least * children.length * AppText.scaleOf(context);
      if (room.maxWidth < least) {
        return Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: AppSpacing.sm,
          children: children,
        );
      }
      // One of them may take a second line, and the others are as high as it.
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: .stretch,
          spacing: AppSpacing.sm,
          children: [for (final child in children) Expanded(child: child)],
        ),
      );
    },
  );
}
