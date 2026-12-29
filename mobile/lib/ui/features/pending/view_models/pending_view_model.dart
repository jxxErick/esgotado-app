import 'dart:async';
import 'dart:collection';

import 'package:collection/collection.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/domain/models/pending_end.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/check_pending_use_case.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/pending/view_models/pending_state.dart';

/// Keeps an eye on what was left halfway, for as long as somebody can see it.
class PendingViewModel({
  required final PendingRepository _pending,
  required final CheckPendingUseCase _check,
  required final ServerClock _clock,
}) extends StateNotifier<PendingState> {
  this : super(const PendingState()) {
    _remembering = _pending.watch().listen(_onItems);
  }

  /// The bank may answer at any time. Seats that are kept only run out of it.
  static const _pace = Duration(seconds: 5);
  static const _least = Duration(seconds: 1);
  static const _untilRead = Duration(seconds: 4);

  StreamSubscription<List<PendingItem>>? _remembering;

  /// What ended and nobody read yet.
  final _ends = Queue<PendingEnd>();

  /// The answer to an old question is of no use.
  var _question = 0;
  Timer? _next;
  Timer? _reading;
  var _isPaused = false;
  var _isFirst = true;

  DateTime get now => _clock.now();

  /// Under another screen, that tells by itself what happens there.
  void pause() {
    _isPaused = true;
    _question++;
    _next?.cancel();
    _ends.clear();
    _tellNext();
  }

  void resume() {
    _isPaused = false;
    unawaited(_ask());
  }

  @override
  void dispose() {
    pause();
    unawaited(_remembering?.cancel());
    super.dispose();
  }

  void _onItems(List<PendingItem> items) {
    state = state.copyWith(items: items);
    // The first ones are from the last time that the app was open.
    if (_isFirst && !_isPaused) {
      unawaited(_ask());
    } else {
      _askLater();
    }
    _isFirst = false;
  }

  Future<void> _ask() async {
    final question = ++_question;
    _next?.cancel();
    final ends = await state.items.map(_check.call).wait;
    if (question != _question) return;
    _ends.addAll(ends.nonNulls);
    if (_reading == null) _tellNext();
    _askLater();
  }

  void _askLater() {
    _next?.cancel();
    if (_isPaused || state.items.isEmpty) return;
    final wait = state.items
        .map((item) => item.kind == .hold ? _leftOf(item) : _pace)
        .min;
    _next = Timer(wait < _least ? _least : wait, () => unawaited(_ask()));
  }

  Duration _leftOf(PendingItem item) => item.expiresAt.difference(now);

  void _tellNext() {
    _reading?.cancel();
    final end = _ends.isEmpty ? null : _ends.removeFirst();
    state = state.copyWith(over: end);
    _reading = end == null ? null : Timer(_untilRead, _tellNext);
  }
}
