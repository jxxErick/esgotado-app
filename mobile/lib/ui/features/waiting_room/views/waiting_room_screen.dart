import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/alarms_sheet.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/core/widgets/failure_page.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/core/widgets/sign_in_first.dart';
import 'package:soldout/ui/features/waiting_room/view_models/waiting_room_state.dart';
import 'package:soldout/ui/features/waiting_room/view_models/waiting_room_view_model.dart';
import 'package:soldout/ui/features/waiting_room/views/queue_slip.dart';
import 'package:soldout/ui/features/waiting_room/views/turn_notice_area.dart';

/// Where the person learns the hour of their turn, and may put the phone away.
class const WaitingRoomScreen({
  required final WaitingRoomViewModel viewModel,
  required final VoidCallback onBack,

  /// The wait is over: what comes now takes the place of this screen.
  required final VoidCallback onTurn,
  super.key,
}) extends StatefulWidget {
  @override
  State<WaitingRoomScreen> createState() => _WaitingRoomScreenState();
}

class _WaitingRoomScreenState extends State<WaitingRoomScreen> {
  WaitingRoomViewModel get _viewModel => widget.viewModel;
  WaitingRoomState get _state => _viewModel.state;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_onNews);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onNews);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Attention(
    onGone: _viewModel.pause,
    onBack: _viewModel.resume,
    child: ListenableBuilder(
      listenable: Listenable.merge([
        _viewModel,
        _viewModel.load,
        _viewModel.signIn,
        _viewModel.turnNoticeOn,
      ]),
      builder: (_, _) => Scaffold(
        appBar: AdaptiveBar(title: 'Fila virtual', onBack: widget.onBack),
        body: _page(),
      ),
    ),
  );

  Widget _page() => switch (_state) {
    WaitingRoomState(wall: SessionEndedFailure()) => _inMargins(_signInFirst()),
    WaitingRoomState(spot: LostTurn(:final endedAt)) => _out(
      title: 'Seu passe venceu às ${endedAt.hourWords}',
      detail:
          'Quer entrar na fila de novo? O lugar é no fim dela, como o de quem '
          'chega agora.',
      join: 'Entrar na fila de novo',
    ),
    WaitingRoomState(isOut: true) => _out(
      title: 'Você não está na fila deste evento',
      detail: 'Entre para pegar um lugar no fim dela.',
      join: 'Entrar na fila',
    ),
    WaitingRoomState(wall: final failure?) => _refused(failure),
    WaitingRoomState(spot: null, :final failure?) => FailurePage(
      failure: failure,
      isTryingAgain: _viewModel.load.isRunning,
      onTryAgain: () => unawaited(_viewModel.load.execute()),
      onSeeEvents: widget.onBack,
    ),
    _ => QueueSlip(state: _state, now: () => _viewModel.now, noticeOf: _notice),
  };

  Widget _notice(PlaceInLine place) => switch (_state.notice) {
    // Not known yet, and for so little that there is nothing to say.
    null => const SizedBox.shrink(),
    final status => TurnNoticeArea(
      status: status,
      hour: place.turnAt.hourWords,
      isAsking: _viewModel.turnNoticeOn.isRunning,
      onTurnOn: () => unawaited(_turnNoticeOn()),
      onTurnOff: () => unawaited(_viewModel.turnNoticeOff.execute()),
      onBeOnTime: () => unawaited(_viewModel.askToBeOnTime.execute()),
      onOpenSettings: _viewModel.openNoticeSettings,
    ),
  };

  Widget _out({
    required String title,
    required String detail,
    required String join,
  }) => _inMargins(
    AlertNote(
      kind: .problem,
      title: title,
      detail: detail,
      actions: [
        ActionButton(
          label: join,
          onPressed: () => unawaited(_viewModel.join.execute()),
        ),
      ],
    ),
  );

  /// Trying again would be of no use: there is nothing to wait for.
  Widget _refused(Failure failure) {
    final (:title, :detail) = failure.words;
    return _inMargins(
      AlertNote(
        kind: .problem,
        title: title,
        detail: detail,
        actions: [
          ActionButton(label: 'Voltar ao evento', onPressed: widget.onBack),
        ],
      ),
    );
  }

  Widget _signInFirst() => SignInFirst(
    reason: 'Entre para ver o seu lugar na fila.',
    isSigningIn: _viewModel.signIn.isRunning,
    failure: switch (_viewModel.signIn.result) {
      Failed(:final failure) => failure,
      _ => null,
    },
    onSignIn: () => unawaited(_viewModel.signIn.execute()),
  );

  Widget _inMargins(Widget child) => PageMargins(
    builder: (_, margins) => SingleChildScrollView(
      padding: margins.copyWith(top: AppSpacing.lg, bottom: AppSpacing.xl),
      child: child,
    ),
  );

  /// Android has a second permission, for the hour. It comes off, and is given
  /// on a page of the settings: nobody should land there without knowing why.
  Future<void> _turnNoticeOn() async {
    await _viewModel.turnNoticeOn.execute();
    if (!mounted || _state.notice != .late) return;
    if (await explainAlarms(context)) await _viewModel.askToBeOnTime.execute();
  }

  void _onNews() {
    if (_state.spot is! QueuePass) return;
    _viewModel.removeListener(_onNews);
    unawaited(HapticFeedback.successNotification());
    // The page changes by itself, and this tells why.
    showPassingNotice(context, 'Chegou a sua vez. Escolha seus assentos.');
    widget.onTurn();
  }
}
