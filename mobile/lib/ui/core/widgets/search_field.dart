import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon_button.dart';

/// Where the person writes what to look for, and wipes it with one touch.
class const SearchField({
  /// Its name, for who cannot see the magnifier.
  required final String label,

  /// What can be written there. It leaves with the first letter.
  required final String hint,
  required final TextEditingController controller,

  /// Also called when the field is wiped.
  required final ValueChanged<String> onChanged,
  final ValueChanged<String>? onSubmitted,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Stack(
      alignment: .centerEnd,
      children: [
        MergeSemantics(
          child: Semantics(
            label: label,
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textInputAction: .search,
              autocorrect: false,
              decoration: InputDecoration(
                hintText: hint,
                prefixIcon: const AdaptiveIcon(
                  .search,
                  color: AppColors.inkSoft,
                ),
                suffixIcon: _isEmpty ? null : const SizedBox(),
              ),
            ),
          ),
        ),
        // Over the field, and not in it: a screen reader would take both for
        // one thing, and nobody would find the button.
        if (!_isEmpty)
          AdaptiveIconButton(.close, label: 'Limpar', onPressed: _wipe),
      ],
    ),
  );

  bool get _isEmpty => controller.text.isEmpty;

  void _wipe() {
    controller.clear();
    onChanged('');
  }
}
