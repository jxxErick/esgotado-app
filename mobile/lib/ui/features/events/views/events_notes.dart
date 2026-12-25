import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/adaptive_spinner.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/wait_builder.dart';

/// Why there is no newer list. With no internet, what the person has already
/// bought still works, and that is what helps the most.
class const EventsFailureNote({
  required final Failure failure,
  required final bool isTryingAgain,
  required final VoidCallback onTryAgain,
  required final VoidCallback onSeeTickets,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isOffline = failure is OfflineFailure;
    final (:title, :detail) = failure.words;
    return AlertNote(
      kind: isOffline ? .offline : .problem,
      title: title,
      detail: isOffline
          ? 'Os eventos precisam de conexão para mostrar os lugares livres de '
                'agora. Seus ingressos abrem do mesmo jeito.'
          : detail,
      actions: [
        if (isOffline)
          ActionButton(label: 'Ver ingressos', onPressed: onSeeTickets),
        ActionButton(
          label: 'Tentar de novo',
          kind: .secondary,
          working: isTryingAgain ? 'Tentando…' : null,
          onPressed: onTryAgain,
        ),
      ],
    );
  }
}

/// The server answered, and there is nothing in the list.
class const NoEvents({
  /// Null when it is not because of them.
  required final VoidCallback? onClearFilters,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: AppSpacing.xl,
    children: [
      Semantics(
        liveRegion: true,
        child: Text(
          onClearFilters == null
              ? 'Nenhum evento à venda por enquanto. Volte daqui a pouco!'
              : 'Nenhum evento encontrado.',
        ),
      ),
      if (onClearFilters != null)
        ActionButton(
          label: 'Limpar filtros',
          kind: .secondary,
          onPressed: onClearFilters,
        ),
    ],
  );
}

/// The end of the list, while there is another page after it.
class const MoreEvents({
  required final bool isLoading,

  /// Null while nothing went wrong.
  required final VoidCallback? onTryAgain,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => onTryAgain == null
      ? WaitBuilder(
          isWaiting: isLoading,
          // The place is always there, for the list not to jump.
          builder: (_, wait) => SizedBox(
            height: AppSizes.button,
            child: wait == .none
                ? null
                : const Center(child: AdaptiveSpinner()),
          ),
        )
      : Column(
          crossAxisAlignment: .stretch,
          spacing: AppSpacing.md,
          children: [
            Semantics(
              liveRegion: true,
              child: const Text(
                'Não deu para carregar mais eventos.',
                textAlign: .center,
              ),
            ),
            ActionButton(
              label: 'Tentar de novo',
              kind: .secondary,
              working: isLoading ? 'Tentando…' : null,
              onPressed: onTryAgain,
            ),
          ],
        );
}
