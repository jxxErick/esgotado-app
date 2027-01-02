import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon_button.dart';

/// Tells where on the screen it was touched: a tablet opens its sheet there.
class const ShareButton({required final ValueChanged<Rect> onShare, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => AdaptiveIconButton(
    .share,
    label: 'Compartilhar',
    onPressed: () => onShare(switch (context.findRenderObject()) {
      final RenderBox button => button.localToGlobal(.zero) & button.size,
      _ => .zero,
    }),
  );
}
