import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';

/// Splits a page in parts: there are no boxes and no shadows to do it.
class const InkRule({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(border: Border(top: AppLines.ink)),
    child: SizedBox(width: .infinity, height: 0),
  );
}
