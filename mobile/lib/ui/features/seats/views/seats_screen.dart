import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_view.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_scaffold.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/ask_to_release.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/core/widgets/failure_page.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/core/widgets/wait_builder.dart';
import 'package:soldout/ui/features/seats/view_models/seats_view_model.dart';
import 'package:soldout/ui/features/seats/views/live_sign.dart';
import 'package:soldout/ui/features/seats/views/map_help.dart';
import 'package:soldout/ui/features/seats/views/seat_camera.dart';
import 'package:soldout/ui/features/seats/views/seat_notices.dart';
import 'package:soldout/ui/features/seats/views/seats_action.dart';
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
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SeatNotices(
    viewModel: viewModel,
    child: Attention(
      onGone: viewModel.pause,
      onBack: viewModel.resume,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          viewModel,
          viewModel.load,
          viewModel.joinLine,
          viewModel.reserve,
          viewModel.release,
          viewModel.swap,
        ]),
        builder: (context, _) => WaitBuilder(
          // Before the first map it is not late, it is coming.
          isWaiting:
              viewModel.state.seats.map != null &&
              !viewModel.state.seats.isLive,
          builder: (_, wait) => SectorDrawingBuilder(
            state: viewModel.state,
            builder: (context, drawing, camera) =>
                _page(context, drawing, camera, isDown: wait != .none),
          ),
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
    final state = viewModel.state;
    final situation = viewModel.situation;
    final view = state.viewFor(
      isListening: MediaQuery.accessibleNavigationOf(context),
    );
    final isBeside =
        state.failure == null &&
        AppSizes.hasActionBeside(MediaQuery.sizeOf(context));
    return ActionScaffold(
      bar: AdaptiveBar(
        title: state.event?.title ?? 'Assentos',
        name: switch (state.event) {
          final event? => 'Assentos, ${event.title}',
          null => null,
        },
        onBack: onBack,
        actions: [if (state.seats.map != null) LiveSign(isDown: isDown)],
      ),
      page: switch (state.failure) {
        final failure? => FailurePage(
          failure: failure,
          isTryingAgain: viewModel.load.isRunning,
          onTryAgain: () => unawaited(viewModel.load.execute()),
          onSeeEvents: onSeeEvents,
        ),
        null => SeatsPage(
          state: state,
          view: view,
          drawing: drawing,
          camera: camera,
          now: () => viewModel.now,
          onOpenSector: viewModel.openSector,
          onTouch: _touch,
        ),
      },
      isBeside: isBeside,
      aside: view == .map
          ? MapHelp(
              hasHold: state.hold != null,
              drawing: drawing,
              camera: camera,
            )
          : null,
      action: situation == null || view == null
          ? null
          : SeatsAction(
              viewModel: viewModel,
              situation: situation,
              view: view,
              isDown: isDown,
              miniature: isBeside
                  ? null
                  : SectorMiniature(drawing: drawing, camera: camera),
              onShow: (view) => _show(view, camera),
              onPay: onPay,
              onRelease: (hold) => unawaited(_release(context, hold)),
              onJoinLine: () => unawaited(_joinLine(context)),
              onSeePlace: onSeePlace,
            ),
    );
  }

  /// The map comes back to the seats of the person, and not to where it was.
  void _show(SeatView view, SeatCamera camera) {
    camera.forget();
    viewModel.show(view);
  }

  void _touch(Seat seat) {
    final before = viewModel.state.chosen;
    viewModel.touch(seat);
    if (viewModel.state.chosen != before) {
      unawaited(HapticFeedback.lightImpact());
    }
  }

  Future<void> _release(BuildContext context, Hold hold) async {
    final isSure = await askToRelease(
      context,
      hold,
      sector: viewModel.state.sector?.name,
    );
    if (isSure && context.mounted) await viewModel.release.execute();
  }

  /// The login opens on top, and what the person asked for goes on after it.
  Future<void> _joinLine(BuildContext context) async {
    await viewModel.joinLine.execute();
    if (!context.mounted) return;
    switch (viewModel.joinLine.result) {
      case Ok(value: true):
        onJoinLine();
      case Failed(:final failure):
        showPassingNotice(context, failure.sentence);
      case Ok() || null:
        break;
    }
  }
}
