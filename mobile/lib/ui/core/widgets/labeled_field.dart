import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';

/// A field with its name above, where it can still be read while typing.
///
/// A screen reader hears the name, what was typed and what is wrong with it as
/// one thing.
class const LabeledField({
  required final String label,
  final TextEditingController? controller,

  /// What becomes of what is typed here.
  final String? help,

  /// How to fix what was typed.
  final String? error,

  /// Counted as the server does, where an emoji takes two or more.
  final int? longest,
  final ValueChanged<String>? onChanged,
  final ValueChanged<String>? onSubmitted,

  /// The person opened the field to type in it.
  final bool autofocus = false,

  /// A code, that no dictionary knows.
  final bool isCode = false,

  /// The field is a part of the page by itself, and its name is the title.
  final bool isSection = false,

  /// Does something with what was typed. It goes at the end of the field or,
  /// when the letters are large, below it.
  final Widget? action,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final support = AppText.supportOf(context);
    final isLarge = AppText.isLargeOf(context);
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: AppSpacing.sm,
      children: [
        ExcludeSemantics(
          child: isSection
              ? Lettering(label, style: AppText.section)
              : Text(
                  label,
                  style: support.strong.copyWith(color: AppColors.ink),
                ),
        ),
        if (action == null || isLarge)
          _field(context)
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: .stretch,
              spacing: AppSpacing.sm,
              children: [
                Expanded(child: _field(context)),
                ?action,
              ],
            ),
          ),
        if (help case final help?)
          ExcludeSemantics(child: Text(help, style: support)),
        if (error case final error?)
          ExcludeSemantics(
            child: Text(error, style: support.copyWith(color: AppColors.red)),
          ),
        if (isLarge) ?action,
      ],
    );
  }

  static TextInputFormatter _upTo(int length) =>
      TextInputFormatter.withFunction(
        (before, after) => after.text.length > length ? before : after,
      );

  /// Between the keyboard and the line where the person types. What is wrong
  /// goes there, in up to two lines, and it is said while the keyboard is up.
  static double _roomBelow(BuildContext context) =>
      28 + 40 * AppText.scaleOf(context);

  Widget _field(BuildContext context) {
    final InputDecorationThemeData(
      :errorBorder,
      :focusedErrorBorder,
    ) = Theme.of(context)
        .inputDecorationTheme;
    return MergeSemantics(
      child: Semantics(
        label: [label, ?help, ?error].join('\n'),
        liveRegion: error != null,
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          autofocus: autofocus,
          autocorrect: !isCode,
          enableSuggestions: !isCode,
          textCapitalization: isCode ? .characters : .words,
          inputFormatters: [if (longest case final longest?) _upTo(longest)],
          scrollPadding: .fromLTRB(20, 20, 20, _roomBelow(context)),
          decoration: error == null
              ? const InputDecoration()
              : InputDecoration(
                  enabledBorder: errorBorder,
                  focusedBorder: focusedErrorBorder,
                ),
        ),
      ),
    );
  }
}
