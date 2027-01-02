import 'dart:async';

import 'package:flutter/widgets.dart';

/// What a screen reader says by itself when it changes. If it were always a
/// live region, it would be said again each time a question on top of it
/// closes, even if by then it is not true anymore. What changes behind a
/// question, or behind another app, is said when the page is back: before that
/// nobody hears it.
class const SaidOnce({
  /// The [child] is said when this changes, unless it is to null.
  required final Object? news,
  required final Widget child,

  /// It comes in the place of something else, and that is news too.
  final bool isSaidAtFirst = false,

  /// Said before the words of the [child], which alone would not tell it all:
  /// the eyes see it change somewhere else.
  final String? opening,

  /// It is what came of a touch of the person. Of two that come together a
  /// reader only tells the last one, so this one lets the other go first.
  final bool isAnswer = false,

  /// It may be back to what it was in a blink, as the last seat of an event.
  /// TalkBack skips words that it is still saying, and of many changes it would
  /// end on the wrong one. So this one waits for them to be over, and is only
  /// said if the person does not know it yet.
  final bool flickers = false,
  super.key,
}) extends StatefulWidget {
  @override
  State<SaidOnce> createState() => _SaidOnceState();
}

class _SaidOnceState extends State<SaidOnce> {
  static const _untilHeard = Duration(seconds: 1);

  /// Back to the page, the reader says where it is, over anything else.
  static const _afterTheTitle = Duration(seconds: 1);
  static const _afterTheOthers = Duration(seconds: 2);
  static const _untilSettled = Duration(seconds: 4);

  /// Android only tells the words that change while they are a live region. In
  /// the ones that had to wait, this is what does: nobody sees it or hears it.
  static const _change = ' ';

  late final AppLifecycleListener _app;
  bool _isUnderAnApp = false;
  bool _isUnderAQuestion = false;

  late bool _isDue = widget.isSaidAtFirst && widget.news != null;
  bool _isNew = false;

  /// It changed when it could not be said.
  bool _isLate = false;

  /// What the person found here, or the last that was said.
  Object? _known;

  /// Runs since the last change of what flickers.
  Timer? _settling;

  /// Runs once the page is back, while it is too early for the news.
  Timer? _arrival;
  Timer? _telling;

  bool get _isBehind => _isUnderAnApp || _isUnderAQuestion;

  @override
  void initState() {
    super.initState();
    _known = widget.news;
    _app = AppLifecycleListener(
      onStateChange: (app) => setState(() => _follow(app)),
    );
    _isUnderAnApp = switch (WidgetsBinding.instance.lifecycleState) {
      .resumed || null => false,
      _ => true,
    };
  }

  @override
  void didUpdateWidget(SaidOnce oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.news == oldWidget.news) return;
    _isDue = widget.news != null;
    if (widget.flickers) {
      _settling?.cancel();
      _settling = Timer(_untilSettled, () {
        _settling = null;
        _isDue = _isDue && widget.news != _known;
        setState(_sayIt);
      });
    }
    _sayIt();
  }

  /// At first, and each time that a question comes over the page or leaves it.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wasBehind = _isBehind;
    _isUnderAQuestion = ModalRoute.isCurrentOf(context) == false;
    _moveFrom(wasBehind: wasBehind);
  }

  void _follow(AppLifecycleState app) {
    final wasBehind = _isBehind;
    _isUnderAnApp = app != .resumed;
    _moveFrom(wasBehind: wasBehind);
  }

  void _moveFrom({required bool wasBehind}) {
    if (wasBehind && !_isBehind) {
      _arrival?.cancel();
      _arrival = Timer(widget.isAnswer ? _afterTheOthers : _afterTheTitle, () {
        _arrival = null;
        setState(_sayIt);
      });
    }
    _sayIt();
  }

  void _sayIt() {
    _telling?.cancel();
    final canBeSaid = !_isBehind && _arrival == null && _settling == null;
    _isNew = _isDue && canBeSaid;
    _isLate = _isDue && (_isLate || !_isNew);
    if (!_isNew) return;
    _known = widget.news;
    _telling = Timer(
      _untilHeard,
      () => setState(() => _isNew = _isDue = _isLate = false),
    );
  }

  @override
  void dispose() {
    _app.dispose();
    _arrival?.cancel();
    _settling?.cancel();
    _telling?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: _isNew,
    label: switch (widget.opening) {
      _ when !_isNew => null,
      final opening? => opening,
      null => _isLate ? _change : null,
    },
    child: widget.child,
  );
}
