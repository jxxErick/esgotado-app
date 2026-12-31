import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';

/// The way out, far from what is touched every day.
class const SignOutArea({required final VoidCallback onSignOut, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    spacing: AppSpacing.sm,
    children: [
      ActionButton(
        label: 'Sair deste aparelho',
        kind: .secondary,
        onPressed: onSignOut,
      ),
      // The site, in the browser of this same phone, may go out with the app.
      Text(
        'Sair apaga daqui o seu login, os ingressos guardados e os avisos '
        'marcados. Em outros aparelhos, você continua na conta.',
        style: AppText.supportOf(context),
      ),
    ],
  );
}
