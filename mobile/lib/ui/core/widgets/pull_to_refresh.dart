import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';

/// Pulling the list down asks for a newer one.
class const PullToRefresh({
  required final RefreshCallback onRefresh,
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => RefreshIndicator.adaptive(
    elevation: 0,
    color: AppColors.vermilion,
    backgroundColor: AppColors.card,
    onRefresh: onRefresh,
    child: child,
  );
}
