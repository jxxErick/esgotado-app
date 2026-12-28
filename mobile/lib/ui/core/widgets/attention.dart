import 'package:flutter/widgets.dart';

/// Tells when nobody is looking anymore, and when somebody is again: the app
/// may be in the background, and the screen may be under another one.
class const Attention({
  required final VoidCallback onGone,
  required final VoidCallback onBack,
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  @override
  State<Attention> createState() => _AttentionState();
}

class _AttentionState extends State<Attention> {
  late final AppLifecycleListener _app;
  var _isAppSeen = true;
  var _isUncovered = true;
  var _wasSeen = true;

  @override
  void initState() {
    super.initState();
    _app = AppLifecycleListener(
      onHide: () {
        _isAppSeen = false;
        _tell();
      },
      onShow: () {
        _isAppSeen = true;
        _tell();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Flutter stops the movements of what is covered, and so do we the rest.
    _isUncovered = TickerMode.valuesOf(context).enabled;
    // Whoever hears of it draws again, and the drawing is not over yet.
    WidgetsBinding.instance.addPostFrameCallback((_) => _tell());
  }

  @override
  void dispose() {
    _app.dispose();
    super.dispose();
  }

  void _tell() {
    final isSeen = _isAppSeen && _isUncovered;
    if (!mounted || isSeen == _wasSeen) return;
    _wasSeen = isSeen;
    isSeen ? widget.onBack() : widget.onGone();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
