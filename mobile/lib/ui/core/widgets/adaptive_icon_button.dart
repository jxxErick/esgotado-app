import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/focus_ring.dart';

/// An icon alone in a button. Whoever cannot see it needs the [label].
class const AdaptiveIconButton(
  final AppIcon icon, {
  required final String label,
  required final VoidCallback? onPressed,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: label,
    style: const ButtonStyle(backgroundBuilder: FocusRing.around),
    icon: AdaptiveIcon(icon),
  );
}
