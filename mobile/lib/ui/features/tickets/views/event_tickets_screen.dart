import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/features/tickets/view_models/event_tickets_state.dart';
import 'package:soldout/ui/features/tickets/view_models/event_tickets_view_model.dart';
import 'package:soldout/ui/features/tickets/views/lit_screen.dart';
import 'package:soldout/ui/features/tickets/views/open_tickets.dart';

/// The open ticket, for the gate to read.
class const EventTicketsScreen({
  required final EventTicketsViewModel viewModel,
  required final VoidCallback onClose,

  /// What the phone does with its screen, and not this page.
  required final VoidCallback onLight,
  required final VoidCallback onDim,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Attention(
    onBack: viewModel.resume,
    child: ListenableBuilder(
      listenable: viewModel,
      builder: (_, _) => switch (viewModel.state) {
        EventTicketsState(:final event?, :final now, :final isOfUse) => _lit(
          isOfUse: isOfUse,
          child: OpenTickets(event: event, now: now, onClose: onClose),
        ),
        // It takes a moment, and there is nothing to say about it.
        EventTicketsState(isRead: false) => const Scaffold(),
        EventTicketsState() => _missing(),
      },
    ),
  );

  /// Nobody needs so much light to look at an old one.
  Widget _lit({required bool isOfUse, required Widget child}) =>
      isOfUse ? LitScreen(onLight: onLight, onDim: onDim, child: child) : child;

  /// A link may ask for tickets that are of somebody else, or on another phone.
  Widget _missing() => Scaffold(
    appBar: AdaptiveBar(title: 'Ingresso', isEnd: true, onBack: onClose),
    body: PageMargins(
      builder: (_, margins) => SingleChildScrollView(
        padding: margins.copyWith(top: AppSpacing.lg, bottom: AppSpacing.xl),
        child: Column(
          crossAxisAlignment: .stretch,
          spacing: AppSpacing.xl,
          children: [
            Semantics(
              liveRegion: true,
              child: const Text(
                'Neste aparelho não há ingressos para esse evento.',
              ),
            ),
            ActionButton(label: 'Ver ingressos', onPressed: onClose),
          ],
        ),
      ),
    ),
  );
}
