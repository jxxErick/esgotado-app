import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/event_filter.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/ui/core/roll_into_sight.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/floating_header.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/paper_sheet.dart';
import 'package:soldout/ui/core/widgets/pull_to_refresh.dart';
import 'package:soldout/ui/features/events/view_models/events_state.dart';
import 'package:soldout/ui/features/events/view_models/events_view_model.dart';
import 'package:soldout/ui/features/events/views/city_sheet.dart';
import 'package:soldout/ui/features/events/views/events_header.dart';
import 'package:soldout/ui/features/events/views/events_list.dart';

/// What is on, the soonest first.
class const EventsScreen({
  required final EventsViewModel viewModel,
  required final ValueChanged<String> onOpenEvent,
  required final VoidCallback onSeeTickets,

  /// The event that is open beside the list. Null when the list is alone.
  final String? openId,
  super.key,
}) extends StatefulWidget {
  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  /// How far from the end the next page starts to come.
  static const _closeToTheEnd = 600.0;

  final _search = TextEditingController();

  /// What the list on the screen was asked for.
  late EventFilter _filter;

  /// The event that the list came with, and where its ticket is. It is brought
  /// into sight once: the others are opened from the list itself.
  late final String? _cameWith;
  final GlobalKey _ticket = GlobalKey();
  var _isInSight = false;

  EventsViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _search.text = _viewModel.state.typed;
    _filter = _viewModel.state.filter;
    _cameWith = widget.openId;
    _viewModel.addListener(_onNews);
    _showOpen();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onNews);
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: NotificationListener<Notification>(
        onNotification: _onMoved,
        child: PullToRefresh(
          onRefresh: _viewModel.refresh.execute,
          child: PageMargins(
            column: .infinity,
            builder: (context, margins) => ListenableBuilder(
              listenable: Listenable.merge([
                _viewModel,
                _viewModel.refresh,
                _viewModel.loadMore,
              ]),
              builder: (context, _) => _page(context, margins),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _page(BuildContext context, EdgeInsets margins) => CustomScrollView(
    // Even a short list can be pulled.
    physics: const AlwaysScrollableScrollPhysics(),
    keyboardDismissBehavior: .onDrag,
    slivers: [
      FloatingHeader(
        child: EventsHeader(
          filter: _viewModel.state.filter,
          search: _search,
          margins: margins,
          canSearch: !_isOffline,
          onSearch: _viewModel.search,
          onChooseCategory: _viewModel.chooseCategory,
          onChooseCity: _askForCity,
        ),
      ),
      SliverPadding(
        padding: margins.copyWith(
          top: 6,
          bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        sliver: EventsList(
          viewModel: _viewModel,
          onOpenEvent: widget.onOpenEvent,
          onSeeTickets: widget.onSeeTickets,
          onClearFilters: _viewModel.clearFilters,
          openId: widget.openId,
          keyOf: (id) => id == _cameWith ? _ticket : ValueKey(id),
        ),
      ),
    ],
  );

  /// Whoever was searching when the internet fell can still change the search.
  bool get _isOffline =>
      _viewModel.state.failure is OfflineFailure &&
      _viewModel.state.filter.isPlain;

  bool _onMoved(Notification notification) {
    final metrics = switch (notification) {
      ScrollUpdateNotification(:final metrics) => metrics,
      // The list may be too short to scroll.
      ScrollMetricsNotification(:final metrics) => metrics,
      _ => null,
    };
    if (metrics != null &&
        metrics.axis == .vertical &&
        metrics.extentAfter < _closeToTheEnd) {
      _viewModel.reachEnd();
    }
    return false;
  }

  /// The list may be in two places, with an event open beside one of them, and
  /// what is asked for in one is asked for in both.
  void _onNews() {
    final EventsState(:typed, :filter) = _viewModel.state;
    if (typed != _search.text) _search.text = typed;
    if (filter != _filter) {
      _filter = filter;
      _toTheTop();
    }
    _showOpen();
  }

  void _askForCity() {
    unawaited(_viewModel.loadCities.execute());
    unawaited(
      showPaperSheet<void>(
        context,
        sheet: (_) =>
            CitySheet(viewModel: _viewModel, onChoose: _viewModel.chooseCity),
      ),
    );
  }

  ScrollController? get _scroll => PrimaryScrollController.maybeOf(context);

  /// Another list is read from its start.
  void _toTheTop() {
    final scroll = _scroll;
    if (scroll != null && scroll.hasClients) scroll.jumpTo(0);
  }

  /// As soon as there is a list, and if the event is in it.
  void _showOpen() {
    final events = _viewModel.state.answer?.events;
    if (_isInSight || _cameWith == null || events == null) return;
    _isInSight = true;
    if (!events.any((event) => event.id == _cameWith)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll case final scroll? when mounted) {
        unawaited(rollIntoSight(_ticket, scroll));
      }
    });
  }
}
