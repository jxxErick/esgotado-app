import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/core/widgets/blank_lines.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/core/widgets/sign_in_first.dart';
import 'package:soldout/ui/core/widgets/tab_page.dart';
import 'package:soldout/ui/features/tickets/view_models/tickets_state.dart';
import 'package:soldout/ui/features/tickets/view_models/tickets_view_model.dart';
import 'package:soldout/ui/features/tickets/views/wallet_list.dart';

/// The wallet. It opens with what the phone has, so having no internet changes
/// nothing in it.
class const TicketsScreen({
  required final TicketsViewModel viewModel,
  required final ValueChanged<EventTickets> onOpen,
  required final VoidCallback onSeeEvents,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Attention(
    tellsAtFirst: true,
    onBack: viewModel.resume,
    child: ListenableBuilder(
      listenable: Listenable.merge([
        viewModel,
        viewModel.refresh,
        viewModel.signIn,
      ]),
      builder: (context, _) => TabPage(
        title: 'Ingressos',
        onRefresh: viewModel.state.isIn ? () => _refresh(context) : null,
        children: _pageOf(context, viewModel.state),
      ),
    ),
  );

  List<Widget> _pageOf(BuildContext context, TicketsState state) =>
      switch (state) {
        // It takes a moment, and there is nothing to say about it.
        TicketsState(wallet: null) => const [],
        TicketsState(wallet: Wallet(events: [_, ...]), :final isIn) => [
          if (!isIn) ...[
            _loginIsOver(context),
            const SizedBox(height: AppSpacing.lg),
          ],
          WalletList(
            state: state,
            onOpen: onOpen,
            onSeeEvents: onSeeEvents,
            onReminder: (isWanted) =>
                unawaited(_setReminder(context, isWanted: isWanted)),
          ),
        ],
        TicketsState(isIn: false) => [_signInFirst()],
        TicketsState(wallet: Wallet(updatedAt: null), :final failure?) => [
          _notYet(failure),
        ],
        TicketsState(wallet: Wallet(updatedAt: null)) => const [
          BlankLines(
            label: 'Carregando os ingressos',
            widths: [0.8, 0.5, 0.6, 0.4],
          ),
        ],
        TicketsState() => [
          Semantics(
            liveRegion: true,
            child: const Text(
              'Você ainda não tem ingressos. Eles aparecem aqui assim que o '
              'pagamento é aprovado.',
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          ActionButton(label: 'Ver eventos', onPressed: onSeeEvents),
        ],
      };

  /// The login ended by itself. Whoever is at the door has to go in anyway.
  Widget _loginIsOver(BuildContext context) => AlertNote(
    kind: .info,
    title: 'Seu login terminou',
    detail:
        'Os ingressos continuam aqui e valem na portaria. Para atualizar, '
        'entre de novo.',
    actions: [
      ActionButton(
        label: 'Entrar',
        kind: .secondary,
        working: viewModel.signIn.isRunning ? 'Entrando…' : null,
        onPressed: () => unawaited(_signInAgain(context)),
      ),
    ],
  );

  Widget _signInFirst() => SignInFirst(
    reason: 'Entre para ver seus ingressos.',
    isSigningIn: viewModel.signIn.isRunning,
    failure: switch (viewModel.signIn.result) {
      Failed(:final failure) => failure,
      _ => null,
    },
    onSignIn: () => unawaited(viewModel.signIn.execute()),
  );

  /// Without the first answer, nobody knows whether there are any.
  Widget _notYet(Failure failure) {
    final (:title, :detail) = failure.words;
    return AlertNote(
      kind: failure is OfflineFailure ? .offline : .problem,
      title: title,
      detail: detail,
      actions: [
        ActionButton(
          label: 'Tentar de novo',
          working: viewModel.refresh.isRunning ? 'Tentando…' : null,
          onPressed: () => unawaited(viewModel.refresh.execute()),
        ),
      ],
    );
  }

  Future<void> _signInAgain(BuildContext context) async {
    await viewModel.signIn.execute();
    if (!context.mounted) return;
    if (viewModel.signIn.result case Failed(:final failure)) {
      showPassingNotice(context, failure.sentence);
    }
  }

  /// The offer leaves with the answer, whatever it is.
  Future<void> _setReminder(
    BuildContext context, {
    required bool isWanted,
  }) async {
    await viewModel.setReminder.execute(isWanted);
    if (!context.mounted) return;
    showPassingNotice(context, switch (viewModel.state.reminder) {
      NoticeStatus(isComing: true) => 'Combinado: o app avisa 3 horas antes.',
      .blocked =>
        'Os avisos estão bloqueados neste aparelho. Dá para liberar pela '
            'Conta.',
      _ => 'Se mudar de ideia, é só ligar o aviso na Conta.',
    });
  }

  /// Who pulled the page waits for something to happen.
  Future<void> _refresh(BuildContext context) async {
    await viewModel.refresh.execute();
    if (!context.mounted) return;
    if (viewModel.refresh.result case Failed(:final failure)) {
      showPassingNotice(context, switch (failure) {
        OfflineFailure() =>
          'Sem internet. Os ingressos guardados continuam valendo.',
        _ => failure.sentence,
      });
    }
  }
}
