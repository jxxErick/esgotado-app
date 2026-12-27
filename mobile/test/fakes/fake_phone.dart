import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// A phone as it leaves the shop: an empty safe, and an empty folder for the
/// app, which goes away with the test. Whoever bought it may listen to the
/// screen.
Future<Directory> emptyPhone({bool hasScreenReader = false}) async {
  FlutterSecureStorage.setMockInitialValues({});
  final folder = await Directory.systemTemp.createTemp('soldout');
  addTearDown(() => _delete(folder));
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  const reader = EventChannel('br.dev.erick.soldout/screen_reader');
  final channels =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        ..setMockMethodCallHandler(paths, (_) async => folder.path)
        ..setMockStreamHandler(
          reader,
          MockStreamHandler.inline(
            onListen: (_, events) => events.success(hasScreenReader),
          ),
        );
  addTearDown(
    () => channels
      ..setMockMethodCallHandler(paths, null)
      ..setMockStreamHandler(reader, null),
  );
  return folder;
}

/// On Windows, a file only goes away after whoever has it open lets it go.
Future<void> _delete(Directory folder) async {
  for (var left = 40; ; left--) {
    try {
      await folder.delete(recursive: true);
      return;
    } on FileSystemException {
      if (left == 0) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }
}
