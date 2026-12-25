import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';

/// Two buttons of the same width in one line or, when their words would not
/// fit in it, one above the other.
class const SideBySide({required final List<Widget> children, super.key})
    extends StatelessWidget {
  /// Two words in each button, with the letter in its own size.
  static const _least = 290.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final fits = room.maxWidth >= _least * AppText.scaleOf(context);
      return Flex(
        direction: fits ? .horizontal : .vertical,
        mainAxisSize: .min,
        crossAxisAlignment: fits ? .center : .stretch,
        spacing: AppSpacing.sm,
        children: fits
            ? [for (final child in children) Expanded(child: child)]
            : children,
      );
    },
  );
}
