import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon_button.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/features/events/view_models/event_view_model.dart';
import 'package:soldout/ui/features/events/views/event_action.dart';
import 'package:soldout/ui/features/events/views/event_failure_note.dart';
import 'package:soldout/ui/features/events/views/event_page.dart';
import 'package:soldout/ui/features/events/views/event_poster.dart';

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
  super.key,
}) extends StatefulWidget {
  @override
  State<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends State<EventScreen> {
  final GlobalKey _title = GlobalKey();
  late final AppLifecycleListener _attention;

  /// The poster has gone up, and the name of the event with it.
  var _isTitleGone = false;

  EventViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _attention = AppLifecycleListener(
      onHide: _viewModel.pause,
      onShow: _viewModel.resume,
    );
  }

  @override
  void dispose() {
    _attention.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _viewModel,
      _viewModel.load,
      _viewModel.joinLine,
    ]),
    builder: (context, _) {
      final event = _viewModel.state.event;
      final failure = _viewModel.state.failure;
      return Scaffold(
        appBar: AdaptiveBar(
          title: event?.title ?? '',
          isOnPoster: failure == null,
          showsTitle: _isTitleGone,
          onBack: widget.onBack,
          actions: [if (event != null) _shareButton(event)],
        ),
        body: PageMargins(
          builder: (context, margins) => failure == null
              ? _page(event, margins)
              : _failure(failure, margins),
        ),
        bottomNavigationBar: event == null ? null : _action(event),
      );
    },
  );

  Widget _page(EventDetails? event, EdgeInsets margins) =>
      NotificationListener<ScrollUpdateNotification>(
        onNotification: _onScrolled,
        // A list that fits does not cut the paper above it.
        child: ClipRect(
          child: ListView(
            padding: .zero,
            children: [
              EventPoster(
                event: event,
                now: _viewModel.now,
                margins: margins,
                titleKey: _title,
              ),
              Padding(
                padding: margins,
                child: event == null
                    ? const BlankEventPage()
                    : EventPage(
                        event: event,
                        seats: _viewModel.state.seats,
                        isOver: _viewModel.situation == .over,
                        onSeeOnMap: () => unawaited(_seeOnMap(event)),
                        onChooseSector: widget.onChooseSeats,
                      ),
              ),
            ],
          ),
        ),
      );

  Widget _failure(Failure failure, EdgeInsets margins) => SingleChildScrollView(
    padding: margins,
    child: EventFailureNote(
      failure: failure,
      isTryingAgain: _viewModel.load.isRunning,
      onTryAgain: () => unawaited(_viewModel.load.execute()),
      onSeeEvents: widget.onBack,
    ),
  );

  Widget? _action(EventDetails event) => switch (_viewModel.situation) {
    null => null,
    final situation => EventAction(
      situation: situation,
      maxSeatsPerOrder: event.maxSeatsPerOrder,
      onChooseSeats: () => widget.onChooseSeats(null),
      onJoinLine: () => unawaited(_joinLine()),
      isSigningIn: _viewModel.joinLine.isRunning,
    ),
  };

  Widget _shareButton(EventDetails event) => Builder(
    builder: (context) => AdaptiveIconButton(
      .share,
      label: 'Compartilhar',
      onPressed: () =>
          widget.onShare(event, switch (context.findRenderObject()) {
            final RenderBox button => button.localToGlobal(.zero) & button.size,
            _ => Rect.zero,
          }),
    ),
  );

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
        final (:title, :detail) = failure.words;
        showPassingNotice(context, '$title. $detail');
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
