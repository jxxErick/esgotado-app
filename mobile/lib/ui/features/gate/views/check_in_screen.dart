import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/domain/models/gate_post.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/system_bars.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/features/gate/view_models/check_in_state.dart';
import 'package:soldout/ui/features/gate/view_models/check_in_view_model.dart';
import 'package:soldout/ui/features/gate/views/answer_area.dart';
import 'package:soldout/ui/features/gate/views/camera_problem_page.dart';
import 'package:soldout/ui/features/gate/views/qr_camera.dart';
import 'package:soldout/ui/features/gate/views/torch_button.dart';

/// Where the tickets are read, one after the other, until the show starts.
class const CheckInScreen({
  required final CheckInViewModel viewModel,
  required final QrCamera camera,
  required final VoidCallback onClose,

  /// The ones of the phone, where the person allows the camera.
  required final VoidCallback onOpenSettings,

  /// How many times the phone shakes, and whether its screen may go off.
  required final ValueChanged<int> onVibrate,
  required final VoidCallback onStayAwake,
  required final VoidCallback onMaySleep,
  super.key,
}) extends StatefulWidget {
  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  late final StreamSubscription<String> _codes;
  ModalRoute<Object?>? _route;
  Reading? _felt;

  @override
  void initState() {
    super.initState();
    final CheckInScreen(:viewModel, :camera, :onStayAwake) = widget;
    onStayAwake();
    viewModel.addListener(_feel);
    _codes = camera.codes.listen((code) {
      // It still sees while the page goes away. Nobody would know of a ticket
      // that was read then.
      if (_route?.isCurrent ?? true) viewModel.see(code);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    unawaited(_codes.cancel());
    widget.viewModel.removeListener(_feel);
    widget.onMaySleep();
    super.dispose();
  }

  /// Whoever is at the door looks at people, and not at the phone.
  void _feel() {
    final last = widget.viewModel.state.last;
    if (last == _felt) return;
    _felt = last;
    if (last != null) widget.onVibrate(last.answer is ValidCheckIn ? 1 : 2);
  }

  @override
  Widget build(BuildContext context) {
    final CheckInScreen(:viewModel, :camera) = widget;
    return Attention(
      tellsAtFirst: true,
      onBack: () => unawaited(camera.turnOn()),
      onGone: () => unawaited(camera.turnOff()),
      child: ListenableBuilder(
        listenable: Listenable.merge([viewModel, camera.state]),
        builder: (_, _) => _page(viewModel.state, camera.state.value),
      ),
    );
  }

  Widget _page(CheckInState state, CameraState camera) {
    final CheckInState(post: GatePost(:event, :gate)) = state;
    final (:problem, :isLit) = camera;
    return AnnotatedRegion(
      value: problem == null ? SystemBars.onColor : SystemBars.onPaper,
      child: Scaffold(
        appBar: AdaptiveBar(
          title: event.title,
          detail: gate,
          paper: AppColors.ink,
          isEnd: true,
          onBack: widget.onClose,
          actions: [
            if (isLit != null)
              TorchButton(
                isLit: isLit,
                onSwitch: () => unawaited(widget.camera.switchLight()),
              ),
          ],
        ),
        body: Stack(
          fit: .expand,
          children: [
            ExcludeSemantics(
              excluding: problem != null,
              child: _cameraAndAnswer(state),
            ),
            if (problem != null)
              ColoredBox(
                color: AppColors.paper,
                child: CameraProblemPage(
                  problem: problem,
                  onOpenSettings: widget.onOpenSettings,
                  onTryAgain: () => unawaited(widget.camera.turnOn()),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Half for each. On a phone that is lying down they go side by side.
  Widget _cameraAndAnswer(CheckInState state) => ColoredBox(
    color: AppColors.ink,
    child: LayoutBuilder(
      builder: (_, room) => Flex(
        direction: room.maxWidth > room.maxHeight ? .horizontal : .vertical,
        crossAxisAlignment: .stretch,
        children: [
          Expanded(child: widget.camera.picture),
          Expanded(child: AnswerArea(state: state)),
        ],
      ),
    ),
  );
}
