import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/gate_post.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/core/widgets/blank_lines.dart';
import 'package:soldout/ui/core/widgets/bottom_area.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/link_button.dart';
import 'package:soldout/ui/core/widgets/tab_page.dart';
import 'package:soldout/ui/features/gate/view_models/gate_state.dart';
import 'package:soldout/ui/features/gate/view_models/gate_view_model.dart';
import 'package:soldout/ui/features/gate/views/event_choice.dart';
import 'package:soldout/ui/features/gate/views/gate_name_field.dart';

/// Where whoever works at the door says which door it is. From the second time
/// on it is all filled in, and one touch away from the camera.
class const GateScreen({
  required final GateViewModel viewModel,
  required final ValueChanged<GatePost> onStart,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Attention(
    tellsAtFirst: true,
    onBack: viewModel.resume,
    child: ListenableBuilder(
      listenable: Listenable.merge([viewModel, viewModel.refresh]),
      builder: (context, _) => TabPage(
        title: 'Portaria',
        onRefresh: viewModel.refresh.execute,
        bottom: viewModel.state.inSight.isEmpty
            ? null
            : BottomArea(isBare: true, child: _start(viewModel.state)),
        children: _pageOf(context, viewModel.state),
      ),
    ),
  );

  List<Widget> _pageOf(BuildContext context, GateState state) => [
    if (state.failure case final failure?) ...[
      _failure(failure),
      const SizedBox(height: AppSpacing.xl),
    ],
    ...switch (state) {
      GateState(events: null, :final failure) => [
        if (failure == null)
          const BlankLines(
            label: 'Carregando os eventos',
            widths: [0.9, 0.5, 0.7, 0.4],
          ),
      ],
      GateState(events: []) => [
        Semantics(
          liveRegion: true,
          child: const Text('Nenhum evento para conferir agora.'),
        ),
      ],
      _ => _setup(context, state),
    },
  ];

  List<Widget> _setup(BuildContext context, GateState state) => [
    Text(
      'Escolha o evento e dê um nome a este portão. O aparelho lembra os dois.',
      style: AppText.supportOf(context),
    ),
    const SizedBox(height: AppSpacing.xl),
    if (state.isEventGone) ...[
      const AlertNote(
        kind: .info,
        title: 'Escolha outro evento',
        detail: 'O que este aparelho conferia não está mais na lista.',
        isNews: true,
      ),
      const SizedBox(height: AppSpacing.xl),
    ],
    Lettering('Evento', style: AppText.section, isTitle: true),
    const SizedBox(height: AppSpacing.md),
    EventChoice(
      events: state.inSight,
      chosenId: state.eventId,
      now: state.now,
      onChosen: viewModel.choose,
    ),
    if (state.hidden case final hidden when hidden > 0)
      Align(
        alignment: .centerStart,
        child: LinkButton(
          label: 'Ver mais $hidden ${hidden == 1 ? 'evento' : 'eventos'}',
          icon: .options,
          onPressed: viewModel.showAll,
        ),
      ),
    const SizedBox(height: AppSpacing.xl),
    GateNameField(name: state.gate, onChanged: viewModel.rename),
  ];

  Widget _start(GateState state) => ActionButton(
    label: 'Começar a ler',
    icon: .scan,
    missing: state.event == null
        ? 'Escolha o evento para começar.'
        : 'Dê um nome ao portão para começar.',
    onPressed: switch (state.post) {
      null => null,
      final post => () {
        unawaited(viewModel.remember(post));
        onStart(post);
      },
    },
  );

  /// The events of before are still there: the one of tonight may be in them.
  Widget _failure(Failure failure) {
    final (:title, :detail) = failure.words;
    return AlertNote(
      kind: failure is OfflineFailure ? .offline : .problem,
      title: title,
      detail: detail,
      actions: [
        ActionButton(
          label: 'Tentar de novo',
          kind: .secondary,
          working: viewModel.refresh.isRunning ? 'Tentando…' : null,
          onPressed: () => unawaited(viewModel.refresh.execute()),
        ),
      ],
    );
  }
}
