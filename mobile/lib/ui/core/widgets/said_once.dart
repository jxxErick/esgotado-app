import 'dart:async';

import 'package:flutter/widgets.dart';

/// What a screen reader says by itself when it changes. If it were always a
/// live region, it would be said again each time a question on top of it
/// closes, even if by then it is not true anymore.
class const SaidOnce({
  /// The [child] is said when this changes, unless it is to null.
  required final Object? news,
  required final Widget child,

  /// It comes in the place of something else, and that is news too.
  final bool isSaidAtFirst = false,
  super.key,
}) extends StatefulWidget {
  @override
  State<SaidOnce> createState() => _SaidOnceState();
}

class _SaidOnceState extends State<SaidOnce> {
  static const _untilHeard = Duration(seconds: 1);

  bool _isNew = false;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    if (widget.isSaidAtFirst) _sayIt();
  }

  @override
  void didUpdateWidget(SaidOnce oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.news != oldWidget.news) _sayIt();
  }

  void _sayIt() {
    _wait?.cancel();
    _isNew = widget.news != null;
    if (_isNew) {
      _wait = Timer(_untilHeard, () => setState(() => _isNew = false));
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, liveRegion: _isNew, child: widget.child);
}
