import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/app.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/router.dart';

/// What the app and its demo have in common before the first screen.
Future<void> startApp(AppConfig config) async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(_licenseOfTheLettering);
  // Android 15 draws behind its bars by itself. This is for the ones before.
  await SystemChrome.setEnabledSystemUIMode(.edgeToEdge);
  runApp(SoldoutApp(router: buildRouter(config)));
}

/// The packages bring their own licenses; a font has to be told.
Stream<LicenseEntry> _licenseOfTheLettering() async* {
  final text = await rootBundle.loadString('assets/fonts/OFL.txt');
  yield LicenseEntryWithLineBreaks(['Archivo'], text);
}
