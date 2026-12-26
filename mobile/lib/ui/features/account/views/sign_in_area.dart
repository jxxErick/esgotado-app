import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/sign_in_page.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';

/// The two doors of the login, and what to expect behind them.
class const SignInArea({
  required final bool isDemo,

  /// The door that the person took, until it leads somewhere.
  required final SignInPage? opened,
  required final Failure? failure,
  required final ValueChanged<SignInPage> onOpen,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: AppSpacing.md,
    children: [
      if (failure case final failure?) _why(failure),
      // On its own, or a screen reader would take the doors for a part of it.
      Semantics(
        container: true,
        child: Text(
          isDemo
              ? 'Aqui você entra como uma cliente de exemplo, sem senha.'
              : 'A conta é a mesma do site. O login abre no navegador, e o app '
                    'nunca vê a sua senha.',
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      _door(.signIn, 'Entrar', kind: .primary),
      _door(.createAccount, 'Criar conta', kind: .secondary),
    ],
  );

  Widget _door(SignInPage page, String label, {required ActionKind kind}) =>
      ActionButton(
        label: label,
        kind: kind,
        working: opened == page ? 'Entrando…' : null,
        onPressed: opened == null ? () => onOpen(page) : null,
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
