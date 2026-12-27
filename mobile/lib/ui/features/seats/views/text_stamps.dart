import 'package:flutter/widgets.dart';

/// Short texts that are drawn over and over. Text is what costs the most to
/// draw, so each one is laid out only once.
class TextStamps({
  required final TextStyle style,
  final TextScaler scaler = .noScaling,
}) {
  final _laidOut = <String, TextPainter>{};

  Size sizeOf(String text) => _of(text).size;

  void draw(Canvas canvas, Offset center, String text) {
    final stamp = _of(text);
    stamp.paint(canvas, center - stamp.size.center(.zero));
  }

  TextPainter _of(String text) => _laidOut[text] ??= TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: .ltr,
    textScaler: scaler,
  )..layout();

  void dispose() {
    for (final stamp in _laidOut.values) {
      stamp.dispose();
    }
    _laidOut.clear();
  }
}

/// Keeps the [TextStamps] of a piece for as long as it is on the screen.
class const TextStampsBuilder({
  required final TextStyle style,
  required final Widget Function(BuildContext context, TextStamps stamps)
  builder,
  final TextScaler scaler = .noScaling,
  super.key,
}) extends StatefulWidget {
  @override
  State<TextStampsBuilder> createState() => _TextStampsBuilderState();
}

class _TextStampsBuilderState extends State<TextStampsBuilder> {
  late TextStamps _stamps;

  @override
  void initState() {
    super.initState();
    _stamps = TextStamps(style: widget.style, scaler: widget.scaler);
  }

  @override
  void didUpdateWidget(TextStampsBuilder old) {
    super.didUpdateWidget(old);
    if (widget.style == old.style && widget.scaler == old.scaler) return;
    _stamps.dispose();
    _stamps = TextStamps(style: widget.style, scaler: widget.scaler);
  }

  @override
  void dispose() {
    _stamps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _stamps);
}
