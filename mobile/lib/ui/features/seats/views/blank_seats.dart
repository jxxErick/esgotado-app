import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/seat_view.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/long_wait_note.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/wait_builder.dart';
import 'package:soldout/ui/features/seats/views/stage_strip.dart';

/// Where the seats are going to be, while they do not come. When that takes
/// less than a blink, there is nothing to see.
class const BlankSeats({
  /// Null while nobody knows how the person likes to choose.
  required final SeatView? view,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => WaitBuilder(
    isWaiting: true,
    builder: (_, wait) => Column(
      crossAxisAlignment: .stretch,
      children: [
        if (view == .map) const StageStrip(),
        if (wait == .long)
          PageMargins(
            builder: (_, margins) => Padding(
              padding: margins.copyWith(top: AppSpacing.sm),
              child: const LongWaitNote(),
            ),
          ),
        if (wait != .none)
          Expanded(
            child: Semantics(
              container: true,
              liveRegion: true,
              label: 'Carregando os assentos',
              child: PageMargins(
                builder: (context, margins) => Padding(
                  padding: margins,
                  child: CustomPaint(
                    size: .infinite,
                    painter: switch (view) {
                      .map => _BlankGrid(
                        pitch: AppSizes.fingerOn(Theme.of(context).platform),
                      ),
                      _ => const _BlankRows(),
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// As many seats as there is room for.
class const _BlankGrid({required final double _pitch}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final seat = Size.square(_pitch - AppSpacing.sm);
    final paint = Paint()..color = AppColors.sand;
    canvas.clipRect(Offset.zero & size);
    for (var y = AppSpacing.xs; y < size.height; y += _pitch) {
      for (var x = 0.0; x < size.width; x += _pitch) {
        canvas.drawRRect(
          .fromRectAndRadius(Offset(x, y) & seat, AppRadii.seat),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BlankGrid old) => old._pitch != _pitch;
}

class const _BlankRows() extends CustomPainter {
  static const _height = 56.0;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Size(size.width, AppSpacing.xl);
    final paint = Paint()..color = AppColors.sand;
    canvas.clipRect(Offset.zero & size);
    for (var y = AppSpacing.lg; y < size.height; y += _height) {
      canvas.drawRect(Offset(0, y) & line, paint);
    }
  }

  @override
  bool shouldRepaint(_BlankRows old) => false;
}
