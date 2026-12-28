import 'dart:async';

import 'package:flutter/widgets.dart';

/// Builds again at each second that passes, until there is no time left.
class const Countdown({
  required final DateTime until,

  /// The hour of the server.
  required final DateTime Function() now,
  required final Widget Function(BuildContext context, Duration left) builder,
  super.key,
}) extends StatefulWidget {
  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  static const _second = Duration(seconds: 1);

  Timer? _next;

  Duration get _left {
    final left = widget.until.difference(widget.now());
    return left.isNegative ? Duration.zero : left;
  }

  @override
  void initState() {
    super.initState();
    _wait();
  }

  @override
  void didUpdateWidget(Countdown old) {
    super.didUpdateWidget(old);
    if (widget.until != old.until) _wait();
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  /// Until the number changes. A second from now would skip one of them, sooner
  /// or later.
  void _wait() {
    _next?.cancel();
    final left = _left;
    if (left == Duration.zero) return;
    final rest = Duration(
      microseconds: left.inMicroseconds % _second.inMicroseconds,
    );
    _next = Timer(rest == Duration.zero ? _second : rest, () {
      setState(() {});
      _wait();
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _left);
}
