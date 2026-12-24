import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';

/// One or two words about the state of something: COM FILA, MEIA, VÁLIDO.
class const StatusBadge(
  final String words, {
  final Color color = AppColors.inkSoft,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: .fromBorderSide(AppLines.ink.copyWith(color: color)),
      borderRadius: const .all(AppRadii.sm),
    ),
    child: Padding(
      padding: const .symmetric(horizontal: 6, vertical: 1),
      child: Lettering(words, style: AppText.badge.copyWith(color: color)),
    ),
  );
}
