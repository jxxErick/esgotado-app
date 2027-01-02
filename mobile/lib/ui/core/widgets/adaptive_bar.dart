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

  /// What a screen reader calls the screen, if the title is also the one of the
  /// screen before it: Android says nothing when the name is the same.
  final String? name,

  /// Under the title, for a screen that is open for hours.
  final String? detail,

  /// A poster, or the night of the gate: a color that goes up to the top of the
  /// screen, bar included. Null is the paper of the page.
  final Color? paper,

  /// Not while the same words are large on the screen.
  final bool showsTitle = true,

  /// There is nothing to go back to: what came before it is over, or is still
  /// there beside it.
  final bool isEnd = false,
  super.key,
}) extends StatelessWidget implements PreferredSizeWidget {
  static const _height = 52.0;
  static const _heightWithDetail = 64.0;

  @override
  Size get preferredSize => .fromHeight(_toolbar);

  double get _toolbar => detail == null ? _height : _heightWithDetail;

  @override
  Widget build(BuildContext context) {
    final words = paper == null ? AppColors.ink : AppColors.card;
    // On the iPhone, what can be touched in a bar has a color of its own.
    final icons = switch (Theme.of(context).platform) {
      .iOS || .macOS when paper == null => AppColors.vermilionDeep,
      _ => words,
    };
    return AppBar(
      toolbarHeight: _toolbar,
      backgroundColor: paper,
      foregroundColor: words,
      iconTheme: IconThemeData(color: icons),
      titleTextStyle: AppText.bodyOf(context).strong.copyWith(color: words),
      excludeHeaderSemantics: !showsTitle,
      leading: AdaptiveIconButton(
        isEnd ? .close : .back,
        label: isEnd ? 'Fechar' : 'Voltar',
        onPressed: onBack,
        isOnInk: paper == AppColors.ink,
      ),
      title: ExcludeSemantics(
        excluding: !showsTitle,
        child: AnimatedOpacity(
          opacity: showsTitle ? 1 : 0,
          duration: AppMotion.change,
          child: switch (detail) {
            null => Text(title, semanticsLabel: name),
            final detail => _withDetail(context, detail),
          },
        ),
      ),
      actions: actions,
    );
  }

  Widget _withDetail(BuildContext context, String detail) => Column(
    crossAxisAlignment: switch (Theme.of(context).platform) {
      .iOS || .macOS => .center,
      _ => .start,
    },
    children: [
      Text(title, semanticsLabel: name, maxLines: 1, overflow: .ellipsis),
      Text(
        detail,
        maxLines: 1,
        overflow: .ellipsis,
        style: TextStyle(
          fontSize: AppText.supportOf(context).fontSize,
          fontWeight: .w400,
        ),
      ),
    ],
  );
}
