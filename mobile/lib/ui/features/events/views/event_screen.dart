import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_scaffold.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/core/widgets/blank_lines.dart';
import 'package:soldout/ui/core/widgets/failure_page.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/features/events/view_models/event_view_model.dart';
import 'package:soldout/ui/features/events/views/event_action.dart';
import 'package:soldout/ui/features/events/views/event_page.dart';
import 'package:soldout/ui/features/events/views/event_poster.dart';
import 'package:soldout/ui/features/events/views/sector_list.dart';
import 'package:soldout/ui/features/events/views/share_button.dart';

/// Everything it takes to decide, and the way in.
class const EventScreen({
  required final EventViewModel viewModel,
  required final VoidCallback onBack,

  /// Told from where on the screen: a tablet opens its sheet there.
  required final void Function(EventDetails event, Rect from) onShare,

  /// Says whether a map opened.
  required final Future<bool> Function(EventDetails event) onSeeOnMap,

  /// In a sector, when the person has touched one.
  required final ValueChanged<String?> onChooseSeats,

  /// With somebody in.
  required final VoidCallback onJoinLine,
  required final ValueChanged<PendingItem> onContinue,

  /// The list is still there, at the left of it.
  final bool isBesideList = false,
  super.key,
}) extends StatefulWidget {
  @override
  State<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends State<EventScreen> {
  final GlobalKey _title = GlobalKey();

  /// The poster has gone up, and the name of the event with it.
  var _isTitleGone = false;

  EventViewModel get _viewModel => widget.viewModel;

  @override
  Widget build(BuildContext context) => Attention(
    onGone: _viewModel.pause,
    onBack: _viewModel.resume,
    child: ListenableBuilder(
      listenable: Listenable.merge([
        _viewModel,
        _viewModel.load,
        _viewModel.joinLine,
      ]),
      builder: (context, _) => _screen(context),
    ),
  );

  Widget _screen(BuildContext context) {
    final event = _viewModel.state.event;
    final failure = _viewModel.state.failure;
    final isBesideList = widget.isBesideList;
    // Two columns are enough.
    final isBeside =
        !isBesideList &&
        failure == null &&
        AppSizes.hasActionBeside(MediaQuery.sizeOf(context));
    final sectors = event == null ? null : _sectors(event);
    return ActionScaffold(
      bar: AdaptiveBar(
        title: _viewModel.state.poster?.title ?? '',
        // The top of the screen has one color, from side to side.
        paper: failure == null || isBesideList ? AppColors.vermilion : null,
        showsTitle: _isTitleGone || failure != null,
        onBack: widget.onBack,
        isEnd: isBesideList,
        actions: [
          if (event != null)
            ShareButton(onShare: (from) => widget.onShare(event, from)),
        ],
      ),
      page: failure == null
          ? PageMargins(
              builder: (_, margins) =>
                  _page(event, margins, sectors: isBeside ? null : sectors),
            )
          : FailurePage(
              failure: failure,
              isTryingAgain: _viewModel.load.isRunning,
              onTryAgain: () => unawaited(_viewModel.load.execute()),
              onSeeEvents: widget.onBack,
            ),
      isBeside: isBeside,
      aside: sectors,
      action: event == null ? null : _action(event),
    );
  }

  Widget _page(
    EventDetails? event,
    EdgeInsets margins, {
    required SectorList? sectors,
  }) => NotificationListener<ScrollUpdateNotification>(
    onNotification: _onScrolled,
    // A list that fits does not cut the paper above it.
    child: ClipRect(
      child: ListView(
        padding: .zero,
        children: [
          EventPoster(
            words: _viewModel.state.poster,
            now: _viewModel.now,
            margins: margins,
            titleKey: _title,
          ),
          Padding(
            padding: margins,
            child: event == null
                ? const BlankLines(
                    label: 'Carregando o evento',
                    widths: [0.6, 0.4, 1, 1, 1],
                  )
                : EventPage(
                    event: event,
                    onSeeOnMap: () => unawaited(_seeOnMap(event)),
                    sectors: sectors,
                  ),
          ),
        ],
      ),
    ),
  );

  SectorList _sectors(EventDetails event) => SectorList(
    sectors: event.sectors,
    seats: _viewModel.state.seats,
    onChoose: _viewModel.situation == .over ? null : widget.onChooseSeats,
  );

  Widget? _action(EventDetails event) => switch (_viewModel.situation) {
    null => null,
    final situation => EventAction(
      situation: situation,
      maxSeatsPerOrder: event.maxSeatsPerOrder,
      onChooseSeats: () => widget.onChooseSeats(null),
      onJoinLine: () => unawaited(_joinLine()),
      isSigningIn: _viewModel.joinLine.isRunning,
      pending: _viewModel.state.pending,
      onContinue: widget.onContinue,
    ),
  };

  bool _onScrolled(ScrollUpdateNotification scroll) {
    final height = _title.currentContext?.size?.height ?? .infinity;
    final isGone = scroll.metrics.pixels > height;
    if (isGone != _isTitleGone) setState(() => _isTitleGone = isGone);
    return false;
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

  Future<void> _seeOnMap(EventDetails event) async {
    final hasOpened = await widget.onSeeOnMap(event);
    if (hasOpened || !mounted) return;
    showPassingNotice(context, 'Não deu para abrir o mapa neste aparelho.');
  }
}
