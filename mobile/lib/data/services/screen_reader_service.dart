import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Whether somebody is listening to the screen instead of looking at it.
class const ScreenReaderService() {
  /// The other end is in `MainActivity.kt`.
  static const _channel = EventChannel('br.dev.erick.soldout/screen_reader');

  /// How it is now, and each change after that. Says nothing on an iPhone,
  /// where Flutter gets it right by itself.
  Stream<bool> watch() => switch (defaultTargetPlatform) {
    .android => _channel.receiveBroadcastStream().cast(),
    _ => const Stream.empty(),
  };
}
