import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon_button.dart';

/// The bar of a screen that goes on from another one: how to go back, where
/// the person is, and little else.
class const AdaptiveBar({
  required final String title,
  required final VoidCallback onBack,
  final List<Widget> actions = const [],

  /// The poster goes up to the top of the screen, bar included.
  final bool isOnPoster = false,

  /// Not while the same words are large on the screen.
  final bool showsTitle = true,
  super.key,
}) extends StatelessWidget implements PreferredSizeWidget {
  static const _height = 52.0;

  @override
  Size get preferredSize => const .fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    final words = isOnPoster ? AppColors.card : AppColors.ink;
    return AppBar(
      toolbarHeight: _height,
      backgroundColor: isOnPoster ? AppColors.vermilion : null,
      foregroundColor: words,
      titleTextStyle: AppText.bodyOf(context).strong.copyWith(color: words),
      excludeHeaderSemantics: !showsTitle,
      leading: AdaptiveIconButton(.back, label: 'Voltar', onPressed: onBack),
      title: ExcludeSemantics(
        excluding: !showsTitle,
        child: AnimatedOpacity(
          opacity: showsTitle ? 1 : 0,
          duration: AppMotion.change,
          child: Text(title),
        ),
      ),
      actions: actions,
    );
  }
}
