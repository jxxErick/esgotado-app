import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/data/services/phone_service.dart';
import 'package:soldout/data/services/screen_service.dart';
import 'package:soldout/domain/models/gate_post.dart';
import 'package:soldout/ui/features/gate/view_models/check_in_view_model.dart';
import 'package:soldout/ui/features/gate/view_models/gate_view_model.dart';
import 'package:soldout/ui/features/gate/views/check_in_screen.dart';
import 'package:soldout/ui/features/gate/views/gate_screen.dart';
import 'package:soldout/ui/features/gate/views/qr_camera.dart';

const gatePath = '/portaria';
const _reading = 'leitura';

typedef OpenCamera = QrCamera Function();

/// The tab of whoever works at the gate, and the camera on top of it.
GoRoute gateRoute(
  ScrollController scroll, {
  required GlobalKey<NavigatorState> wholeScreen,
  required OpenCamera openCamera,

  /// Where a link to the gate leads everybody else.
  required String otherwise,
}) => GoRoute(
  path: gatePath,
  redirect: (context, _) {
    final who = context.read<SessionRepository>().session.value;
    return who?.worksAtGate ?? false ? null : otherwise;
  },
  builder: (_, _) => PrimaryScrollController(
    controller: scroll,
    child: ChangeNotifierProvider(
      create: (context) => GateViewModel(
        checkIns: context.read(),
        sessions: context.read(),
        settings: context.read(),
        clock: context.read(),
      ),
      builder: (context, _) => GateScreen(
        viewModel: context.read(),
        onStart: (post) => context.go('$gatePath/$_reading', extra: post),
      ),
    ),
  ),
  routes: [_readingRoute(wholeScreen, openCamera)],
);

/// The tabs are gone: until the show starts, there is nothing else to do.
GoRoute _readingRoute(
  GlobalKey<NavigatorState> wholeScreen,
  OpenCamera openCamera,
) => GoRoute(
  path: _reading,
  parentNavigatorKey: wholeScreen,
  // The address does not say which gate it is, so a link cannot open it.
  redirect: (_, state) => state.extra is GatePost ? null : gatePath,
  builder: (_, state) => switch (state.extra) {
    final GatePost post => _readingAt(post, openCamera),
    _ => const SizedBox.shrink(),
  },
);

Widget _readingAt(GatePost post, OpenCamera openCamera) => MultiProvider(
  providers: [
    Provider(
      create: (_) => openCamera(),
      dispose: (_, camera) => camera.dispose(),
    ),
    ChangeNotifierProvider(
      create: (context) => CheckInViewModel(
        post: post,
        checkIns: context.read(),
        sessions: context.read(),
        clock: context.read(),
      ),
    ),
  ],
  builder: (context, _) {
    final phone = context.read<PhoneService>();
    final screen = context.read<ScreenService>();
    return CheckInScreen(
      viewModel: context.read(),
      camera: context.read(),
      onClose: context.pop,
      onOpenSettings: () => unawaited(phone.openSettings()),
      onVibrate: (times) => unawaited(phone.vibrate(times: times)),
      onStayAwake: () => unawaited(screen.stayAwake()),
      onMaySleep: () => unawaited(screen.maySleep()),
    );
  },
);
