import 'dart:ui' show FramePhase, FrameTiming;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:soldout/main.dart' as app;
import 'package:soldout/ui/features/events/views/event_ticket.dart';

/// Measures RNFM07 of docs/mobile/01-requirements.md. It is the app as it goes
/// to the phone, and tells in the log at what time the events were on the
/// screen. When somebody asked for it to open, only Android knows:
/// scripts/measure-mobile-start.mjs runs this, and puts the two together.
///
/// In debug the app is many times slower, and its numbers mean nothing.
Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  int? withEvents;
  // After each frame, and with no need of more of them than the app asks for.
  binding.addPersistentFrameCallback((_) {
    if (withEvents == null && _hasEvents()) {
      withEvents = binding.platformDispatcher.frameData.frameNumber;
    }
  });
  final frames = <FrameTiming>[];
  void onTimings(List<FrameTiming> news) {
    frames.addAll(news);
    final full = frames.firstWhereOrNull((it) => it.frameNumber == withEvents);
    if (full == null) return;
    binding.removeTimingsCallback(onTimings);
    const mode = kReleaseMode ? '' : ' (NOT RELEASE: DOES NOT COUNT)';
    debugPrint(
      'RNFM07$mode: first frame ${_hourOf(frames.first)}, '
      'events ${_hourOf(full)}',
    );
  }

  binding.addTimingsCallback(onTimings);
  await app.main();
}

bool _hasEvents() {
  var found = false;
  void look(Element element) {
    if (found) return;
    found = element.widget is EventTicket;
    if (!found) element.visitChildren(look);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(look);
  return found;
}

/// When the frame was ready for the screen, in milliseconds of the clock that
/// Android writes its log with.
int _hourOf(FrameTiming frame) =>
    frame.timestampInMicroseconds(FramePhase.rasterFinishWallTime) ~/ 1000;
