import 'package:flutter/widgets.dart';
import 'package:qr/qr.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';

/// A code for a camera to read, as large as its place: ink on white, with the
/// empty border that cameras look for.
class const QrDrawing({
  required final String data,

  /// What the code is for. Nobody can listen to the rest of it.
  required final String label,
  super.key,
}) extends StatefulWidget {
  @override
  State<QrDrawing> createState() => _QrDrawingState();
}

class _QrDrawingState extends State<QrDrawing> {
  /// Takes a few milliseconds to find, so it is done once.
  late QrImage _code = _codeOf(widget.data);

  static QrImage _codeOf(String data) =>
      QrImage(QrCode(payload: .fromString(data)));

  @override
  void didUpdateWidget(QrDrawing old) {
    super.didUpdateWidget(old);
    if (widget.data != old.data) _code = _codeOf(widget.data);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    image: true,
    label: widget.label,
    child: AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        painter: _QrPainter(_code, MediaQuery.devicePixelRatioOf(context)),
      ),
    ),
  );
}

class const _QrPainter(final QrImage code, final double pixelRatio)
    extends CustomPainter {
  /// In squares of the code, on each side.
  static const _border = 4;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(.fromLTWH(0, 0, size.width, size.height), _white);
    final count = code.moduleCount;
    // Each square takes whole pixels, or there would be lines between them.
    final pixels = size.width * pixelRatio / (count + 2 * _border);
    final side = pixels.floorToDouble() / pixelRatio;
    final start = (size.width - side * count) / 2;
    final squares = Path();
    for (var row = 0; row < count; row++) {
      for (var column = 0; column < count; column++) {
        if (!code.isDark(row, column)) continue;
        squares.addRect(
          .fromLTWH(start + column * side, start + row * side, side, side),
        );
      }
    }
    canvas.drawPath(squares, _ink);
  }

  static final _white = Paint()..color = AppColors.card;
  static final _ink = Paint()
    ..color = AppColors.ink
    ..isAntiAlias = false;

  @override
  bool shouldRepaint(_QrPainter old) =>
      code != old.code || pixelRatio != old.pixelRatio;
}
