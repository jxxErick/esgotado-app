import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:soldout/app.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/dependencies.dart';
import 'package:soldout/config/gate_routes.dart';
import 'package:soldout/config/notices.dart';
import 'package:soldout/config/router.dart';
import 'package:soldout/config/storage.dart';
import 'package:soldout/data/services/login_page_service.dart';
import 'package:soldout/data/services/screen_reader_service.dart';
import 'package:soldout/domain/models/server_clock.dart';

/// What the app and its demo have in common before the first screen. All that
/// changes between them is who is on the other side: of the [network], of the
/// [loginPage], and of the camera at the gate.
Future<void> startApp(
  AppConfig config, {
  required http.Client network,
  required LoginPageService loginPage,
  required OpenCamera openCamera,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(_licenseOfTheLettering);
  if (kDebugMode) _showTheLog();
  // Android 15 draws behind its bars by itself. This is for the ones before.
  unawaited(SystemChrome.setEnabledSystemUIMode(.edgeToEdge));
  final clock = ServerClock();
  final (database, notices) = await (openStorage(), openNotices(clock)).wait;
  final dependencies = await buildDependencies(
    config: config,
    clock: clock,
    network: network,
    loginPage: loginPage,
    database: database,
    notices: notices,
  );
  runApp(
    MultiProvider(
      providers: dependencies,
      child: SoldoutApp(
        router: buildRouter(config, notices: notices, openCamera: openCamera),
        screenReader: const ScreenReaderService().watch(),
      ),
    ),
  );
}

/// The log is for who is developing the app. Whoever only uses it has none.
void _showTheLog() {
  Logger.root.onRecord.listen(
    (record) => developer.log(
      record.message,
      name: record.loggerName,
      level: record.level.value,
      time: record.time,
    ),
  );
}

/// The packages bring their own licenses; a font has to be told.
Stream<LicenseEntry> _licenseOfTheLettering() async* {
  final text = await rootBundle.loadString('assets/fonts/OFL.txt');
  yield LicenseEntryWithLineBreaks(['Archivo'], text);
}
