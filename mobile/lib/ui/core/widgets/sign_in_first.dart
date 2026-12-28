import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';

/// In the place of what only its owner can see. The login opens on top, and the
/// person comes back to this same place.
class const SignInFirst({
  /// "Entre para ver seus pedidos."
  required final String reason,
  required final bool isSigningIn,

  /// Why the last try did not work.
  required final Failure? failure,
  required final VoidCallback onSignIn,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    spacing: AppSpacing.lg,
    children: [
      if (failure case final failure?) _why(failure),
      Semantics(container: true, child: Text(reason)),
      ActionButton(
        label: 'Entrar',
        working: isSigningIn ? 'Entrando…' : null,
        onPressed: onSignIn,
      ),
    ],
  );

  Widget _why(Failure failure) {
    final (:title, :detail) = failure.words;
    return AlertNote(
      kind: failure is OfflineFailure ? .offline : .problem,
      title: title,
      detail: detail,
    );
  }
}
