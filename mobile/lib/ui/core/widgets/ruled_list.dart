import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';

/// Rows with a soft line between them.
class const RuledList({
  required final List<Widget> children,

  /// With a line above the first and below the last, when there is nothing
  /// else to hold them.
  final bool isClosed = false,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      for (final (index, child) in children.indexed)
        DecoratedBox(
          position: .foreground,
          decoration: BoxDecoration(
            border: Border(
              top: index > 0 || isClosed ? AppLines.soft : BorderSide.none,
              bottom: index == children.length - 1 && isClosed
                  ? AppLines.soft
                  : BorderSide.none,
            ),
          ),
          child: child,
        ),
    ],
  );
}
