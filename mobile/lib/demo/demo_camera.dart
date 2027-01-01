import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:soldout/demo/demo_sample.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/features/gate/view_models/check_in_view_model.dart';
import 'package:soldout/ui/features/gate/views/qr_camera.dart';

/// Nobody has a ticket of the demo to point a phone at. Here there are some,
/// and a touch on one holds it up for a moment.
class DemoCamera() implements QrCamera {
  static const _held = Duration(milliseconds: 500);

  /// Of a camera that takes its time.
  static const _pace = Duration(milliseconds: 100);

  final _codes = StreamController<String>.broadcast();

  @override
  final ValueNotifier<CameraState> state = ValueNotifier((
    problem: null,
    isLit: null,
  ));

  @override
  Stream<String> get codes => _codes.stream;

  @override
  Widget get picture => _Samples(
    onShown: (sample) => unawaited(_holdUp(sample)),
    isBackAfter: _held + CheckInViewModel.away,
  );

  Future<void> _holdUp(DemoSample sample) async {
    for (var time = Duration.zero; time < _held; time += _pace) {
      if (_codes.isClosed) return;
      _codes.add(sample.code);
      await Future<void>.delayed(_pace);
    }
  }

  @override
  Future<void> turnOn() async {}

  @override
  Future<void> turnOff() async {}

  @override
  Future<void> switchLight() async {}

  @override
  void dispose() {
    unawaited(_codes.close());
    state.dispose();
  }
}

class const _Samples({
  required final ValueChanged<DemoSample> onShown,

  /// Until then the gate takes it for the same person, still there. A button
  /// that does nothing would look broken.
  required final Duration isBackAfter,
}) extends StatefulWidget {
  @override
  State<_Samples> createState() => _SamplesState();
}

class _SamplesState extends State<_Samples> {
  final _shown = <DemoSample, Timer>{};

  void _show(DemoSample sample) {
    widget.onShown(sample);
    final back = Timer(
      widget.isBackAfter,
      () => setState(() => _shown.remove(sample)),
    );
    setState(() => _shown[sample] = back);
  }

  @override
  void dispose() {
    for (final back in _shown.values) {
      back.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.sand,
    child: SizedBox.expand(
      child: SingleChildScrollView(
        padding: const .all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: .stretch,
          spacing: AppSpacing.md,
          children: [
            Text(
              'Na demonstração, um toque põe o ingresso na frente da câmera. '
              'O mesmo só conta de novo depois de '
              '${CheckInViewModel.away.inSeconds} segundos.',
            ),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final sample in DemoSample.values)
                  ActionButton(
                    label: sample.label,
                    kind: .secondary,
                    onPressed: _shown.containsKey(sample)
                        ? null
                        : () => _show(sample),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
