import 'dart:async';

import 'package:soldout/data/repositories/event_repository.dart';
import 'package:soldout/data/repositories/settings_repository.dart';
import 'package:soldout/domain/models/event_category.dart';
import 'package:soldout/domain/models/event_filter.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/plain_text.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/events/view_models/events_state.dart';

class EventsViewModel({
  required final EventRepository _events,
  required final SettingsRepository _settings,
  required final ServerClock _clock,
}) extends StateNotifier<EventsState> {
  this : super(const EventsState());

  /// Long enough for the next letter to come.
  static const _typing = Duration(milliseconds: 300);

  /// Lists what the person saw the last time, in the same city.
  late final open = Command0<void>(_open);

  /// Asks for the same list again.
  late final refresh = Command0<void>(_find);

  late final loadMore = Command0<void>(_loadMore);
  late final loadCities = Command0<List<String>>(_events.cities);

  Timer? _nextLetter;

  DateTime get now => _clock.now();

  /// The cities with events that have in their names what was [typed]. While
  /// the server does not tell which they are, the ones on the list will do.
  List<String> citiesLike(String typed) {
    final cities = switch (loadCities.result) {
      Ok(:final value) => value,
      _ => [...?state.showcase?.events.map((it) => it.city)].inOrder,
    };
    return [
      for (final city in cities)
        if (city.plain.contains(typed.plain)) city,
    ];
  }

  void search(String text) {
    state = state.copyWith(typed: text);
    _nextLetter?.cancel();
    _nextLetter = Timer(
      _typing,
      () => _choose(state.filter.copyWith(text: text)),
    );
  }

  /// Without a [category], all of them.
  void chooseCategory(EventCategory? category) =>
      _choose(state.filter.copyWith(category: category));

  /// The city is remembered for the next time. An empty one is all of them.
  void chooseCity(String city) {
    unawaited(_settings.rememberCity(city));
    _choose(state.filter.copyWith(city: city));
  }

  void clearFilters() {
    _nextLetter?.cancel();
    state = state.copyWith(typed: '');
    unawaited(_settings.rememberCity(''));
    _choose(const EventFilter());
  }

  /// The end of the list is on the screen.
  void reachEnd() {
    if (state.isEndless) unawaited(loadMore.execute());
  }

  @override
  void dispose() {
    _nextLetter?.cancel();
    for (final command in [open, refresh, loadMore, loadCities]) {
      command.dispose();
    }
    super.dispose();
  }

  void _choose(EventFilter filter) {
    if (filter == state.filter) return;
    state = state.copyWith(filter: filter, failure: null, moreFailure: null);
    unawaited(_find());
  }

  Future<Result<void>> _open() async {
    final city = await _settings.city();
    state = state.copyWith(filter: state.filter.copyWith(city: city));
    return await _find();
  }

  Future<Result<void>> _find() async {
    final filter = state.filter;
    final answer = await _events.find(filter);
    // The person may have asked for something else in the meantime.
    if (filter != state.filter) return answer;
    switch (answer) {
      case Ok(:final value):
        state = EventsState(
          typed: state.typed,
          filter: filter,
          showcase: value,
        );
      case Failed(:final failure):
        await _makeDoWith(failure);
    }
    return answer;
  }

  /// What is on the screen is better than nothing, and what the phone kept is
  /// too.
  Future<void> _makeDoWith(Failure failure) async {
    final filter = state.filter;
    final showcase = state.answer ?? await _events.saved(filter);
    if (filter != state.filter) return;
    state = state.copyWith(showcase: showcase, failure: failure);
  }

  Future<Result<void>> _loadMore() async {
    final showcase = state.answer;
    if (showcase == null || !showcase.hasMore) return const Ok(null);
    final answer = await _events.find(showcase.filter, page: showcase.pages);
    // Another list may have taken its place in the meantime.
    if (!identical(showcase, state.showcase)) return const Ok(null);
    state = switch (answer) {
      Ok(:final value) => state.copyWith(
        showcase: showcase.followedBy(value),
        moreFailure: null,
      ),
      Failed(:final failure) => state.copyWith(moreFailure: failure),
    };
    return answer;
  }
}
