import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/start_app.dart';
import 'package:soldout/demo/demo_bank_page.dart';
import 'package:soldout/demo/demo_camera.dart';
import 'package:soldout/demo/demo_http_client.dart';
import 'package:soldout/demo/demo_login_page_service.dart';
import 'package:soldout/demo/demo_memory.dart';

/// The app with a make-believe server inside, for whoever has none to call.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final folder = await getApplicationSupportDirectory();
  final internet = ValueNotifier(true);
  final crowd = ValueNotifier(false);
  final server = DemoHttpClient(
    memory: DemoMemory(File('${folder.path}/demo.json')),
    internet: internet,
    crowd: crowd,
  );
  final loginPage = DemoLoginPageService();
  await startApp(
    AppConfig.demo(
      internet: internet,
      crowd: crowd,
      hurryLines: server.hurryLines,
      callTheGate: loginPage.callTheGate,
      bank: (chargeId) => DemoBankPage(bank: server.bank, chargeId: chargeId),
    ),
    network: server,
    loginPage: loginPage,
    openCamera: DemoCamera.new,
  );
}
