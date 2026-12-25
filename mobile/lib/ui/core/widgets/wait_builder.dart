import 'dart:async';

import 'package:flutter/widgets.dart';

/// How long a wait has been.
enum Wait {
  /// So short that saying anything would only blink.
  none,

  /// It has been noticed.
  seen,

  /// It needs a word: when the sales open, it may take half a minute.
  long,
}

/// Counts a wait, for the screen to say something only when it is worth it.
class const WaitBuilder({
  required final bool isWaiting,
  required final Widget Function(BuildContext context, Wait wait) builder,
  super.key,
}) extends StatefulWidget {
  @override
  State<WaitBuilder> createState() => _WaitBuilderState();
}

class _WaitBuilderState extends State<WaitBuilder> {
  static const _untilSeen = Duration(milliseconds: 300);
  static const _untilLong = Duration(seconds: 5);

  final _timers = <Timer>[];
  Wait _wait = .none;

  @override
  void initState() {
    super.initState();
    if (widget.isWaiting) _start();
  }

  @override
  void didUpdateWidget(WaitBuilder old) {
    super.didUpdateWidget(old);
    if (widget.isWaiting == old.isWaiting) return;
    _stop();
    if (widget.isWaiting) _start();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _start() => _timers.addAll([
    Timer(_untilSeen, () => setState(() => _wait = .seen)),
    Timer(_untilLong, () => setState(() => _wait = .long)),
  ]);

  void _stop() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
    _wait = .none;
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _wait);
}
