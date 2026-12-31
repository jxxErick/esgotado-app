import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_notice.dart';
import 'package:soldout/domain/models/seat_view.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/ask_to_release.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/core/widgets/failure_page.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/core/widgets/wait_builder.dart';
import 'package:soldout/ui/features/seats/view_models/seats_view_model.dart';
import 'package:soldout/ui/features/seats/views/live_sign.dart';
import 'package:soldout/ui/features/seats/views/open_hold_sheet.dart';
import 'package:soldout/ui/features/seats/views/seat_camera.dart';
import 'package:soldout/ui/features/seats/views/seat_notice_words.dart';
import 'package:soldout/ui/features/seats/views/seats_bottom.dart';
import 'package:soldout/ui/features/seats/views/seats_page.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing_builder.dart';
import 'package:soldout/ui/features/seats/views/sector_miniature.dart';

/// Where the person takes the seats before the others do.
class const SeatsScreen({
  required final SeatsViewModel viewModel,
  required final VoidCallback onBack,
  required final VoidCallback onSeeEvents,
  required final ValueChanged<Hold> onPay,

  /// With somebody in.
  required final VoidCallback onJoinLine,

  /// For who is in the line already.
  required final VoidCallback onSeePlace,
  super.key,
}) extends StatefulWidget {
  @override
  State<SeatsScreen> createState() => _SeatsScreenState();
}

class _SeatsScreenState extends State<SeatsScreen> {
  SeatsViewModel get _viewModel => widget.viewModel;

  /// The open one, whose seats go without its name.
  String? get _sector => _viewModel.state.sector?.name;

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
        _viewModel.joinLine,
        _viewModel.reserve,
        _viewModel.release,
        _viewModel.swap,
      ]),
      builder: (context, _) => WaitBuilder(
        // Before the first map it is not late, it is coming.
        isWaiting:
            _viewModel.state.seats.map != null &&
            !_viewModel.state.seats.isLive,
        builder: (_, wait) => SectorDrawingBuilder(
          state: _viewModel.state,
          builder: (context, drawing, camera) =>
              _page(context, drawing, camera, isDown: wait != .none),
        ),
      ),
    ),
  );

  Widget _page(
    BuildContext context,
    SectorDrawing? drawing,
    SeatCamera camera, {
    required bool isDown,
  }) {
    final state = _viewModel.state;
    final situation = _viewModel.situation;
    final view = state.viewFor(
      isListening: MediaQuery.accessibleNavigationOf(context),
    );
    return Scaffold(
      appBar: AdaptiveBar(
        title: state.event?.title ?? '',
        onBack: widget.onBack,
        actions: [if (state.seats.map != null) LiveSign(isDown: isDown)],
      ),
      body: switch (state.failure) {
        final failure? => FailurePage(
          failure: failure,
          isTryingAgain: _viewModel.load.isRunning,
          onTryAgain: () => unawaited(_viewModel.load.execute()),
          onSeeEvents: widget.onSeeEvents,
        ),
        null => SeatsPage(
          state: state,
          view: view,
          drawing: drawing,
          camera: camera,
          now: () => _viewModel.now,
          onOpenSector: _viewModel.openSector,
          onTouch: _touch,
        ),
      },
      bottomNavigationBar: situation == null || view == null
          ? null
          : SeatsBottom(
              viewModel: _viewModel,
              situation: situation,
              view: view,
              isDown: isDown,
              miniature: SectorMiniature(drawing: drawing, camera: camera),
              onShow: (view) => _show(view, camera),
              onPay: widget.onPay,
              onRelease: (hold) => unawaited(_release(hold)),
              onJoinLine: () => unawaited(_joinLine()),
              onSeePlace: widget.onSeePlace,
            ),
    );
  }

  /// The map comes back to the seats of the person, and not to where it was.
  void _show(SeatView view, SeatCamera camera) {
    camera.forget();
    _viewModel.show(view);
  }

  void _touch(Seat seat) {
    final before = _viewModel.state.chosen;
    _viewModel.touch(seat);
    if (_viewModel.state.chosen != before) {
      unawaited(HapticFeedback.lightImpact());
    }
  }

  void _onNews() {
    final notice = _viewModel.state.notice;
    if (notice == null) return;
    _viewModel.noticeShown();
    if (notice is SeatsLost) unawaited(HapticFeedback.warningNotification());
    if (notice is TurnCame) unawaited(HapticFeedback.successNotification());
    if (notice case HoldFound(:final hold)) return unawaited(_offer(hold));
    if (notice.wordsIn(_sector) case final words?) {
      showPassingNotice(context, words);
    }
  }

  Future<void> _offer(Hold hold) async {
    final wantsChosen = await askWhichToKeep(
      context,
      hold,
      isOrdered: _viewModel.state.isOrdered,
      chosen: _viewModel.state.chosen,
      sector: _sector,
    );
    if (!mounted) return;
    switch (wantsChosen) {
      case true:
        await _viewModel.swap.execute();
      case false:
        _viewModel.giveUpChoice();
      case null:
        break;
    }
  }

  Future<void> _release(Hold hold) async {
    final isSure = await askToRelease(context, hold, sector: _sector);
    if (isSure && mounted) await _viewModel.release.execute();
  }

  /// The login opens on top, and what the person asked for goes on after it.
  Future<void> _joinLine() async {
    await _viewModel.joinLine.execute();
    if (!mounted) return;
    switch (_viewModel.joinLine.result) {
      case Ok(value: true):
        widget.onJoinLine();
      case Failed(:final failure):
        showPassingNotice(context, failure.sentence);
      case Ok() || null:
        break;
    }
  }
}
