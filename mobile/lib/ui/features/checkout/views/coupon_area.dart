import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/coupon.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/labeled_field.dart';
import 'package:soldout/ui/core/widgets/link_button.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';
import 'package:soldout/ui/core/widgets/says_if_open.dart';

/// Few people have one, so it is out of the way until somebody asks for it.
class const CouponArea({
  required final Coupon? coupon,

  /// Null while the field is folded.
  required final String? typed,
  required final Failure? refusal,
  required final bool isChecking,

  /// An order went with what is here.
  required final bool isLocked,
  required final ValueChanged<String> onTyped,
  required final VoidCallback onApply,
  required final VoidCallback onRemove,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => switch ((coupon, typed)) {
    (final coupon?, _) => _applied(context, coupon),
    (null, final typed?) => Column(
      crossAxisAlignment: .start,
      spacing: AppSpacing.sm,
      children: [
        _fold(isOpen: true),
        _CouponField(
          typed: typed,
          refusal: refusal,
          isChecking: isChecking,
          onTyped: onTyped,
          onApply: isLocked ? null : onApply,
        ),
      ],
    ),
    (null, null) => Align(alignment: .centerLeft, child: _fold(isOpen: false)),
  };

  Widget _fold({required bool isOpen}) => SaysIfOpen(
    isOpen: isOpen,
    child: LinkButton(
      label: 'Tenho um cupom',
      icon: isOpen ? .fold : .options,
      isOff: isLocked || isChecking,
      onPressed: isOpen ? onRemove : () => onTyped(''),
    ),
  );

  Widget _applied(BuildContext context, Coupon coupon) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.greenTint,
      border: .fromBorderSide(AppLines.ink.copyWith(color: AppColors.green)),
      borderRadius: const .all(AppRadii.md),
    ),
    child: Padding(
      padding: const .symmetric(horizontal: AppSpacing.md),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          const AdaptiveIcon(.chosen, color: AppColors.green),
          Expanded(child: _words(context, coupon)),
          if (!isLocked) LinkButton(label: 'Tirar', onPressed: onRemove),
        ],
      ),
    ),
  );

  Widget _words(BuildContext context, Coupon coupon) => SaidOnce(
    news: coupon,
    isSaidAtFirst: true,
    child: Padding(
      padding: const .symmetric(vertical: AppSpacing.md),
      child: Text.rich(
        TextSpan(
          text: coupon.code,
          style: AppText.bodyOf(context).strong,
          children: [
            TextSpan(
              text: ', ${coupon.percentOff}% de desconto',
              style: AppText.bodyOf(context),
            ),
          ],
        ),
      ),
    ),
  );
}

class const _CouponField({
  required final String typed,
  required final Failure? refusal,
  required final bool isChecking,
  required final ValueChanged<String> onTyped,
  required final VoidCallback? onApply,
}) extends StatefulWidget {
  @override
  State<_CouponField> createState() => _CouponFieldState();
}

class _CouponFieldState extends State<_CouponField> {
  /// A code that was refused later on comes back with the field.
  late final _code = TextEditingController(text: widget.typed);

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LabeledField(
    label: 'Código do cupom',
    controller: _code,
    error: widget.refusal?.sentence,
    isCode: true,
    autofocus: widget.typed.isEmpty,
    onChanged: widget.onTyped,
    onSubmitted: (_) => widget.onApply?.call(),
    action: ActionButton(
      label: 'Aplicar',
      kind: .secondary,
      height: AppSizes.field,
      working: widget.isChecking ? 'Conferindo…' : null,
      onPressed: widget.typed.trim().isEmpty ? null : widget.onApply,
    ),
  );
}
