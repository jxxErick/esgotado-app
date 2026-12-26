import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/start_app.dart';
import 'package:soldout/demo/demo_http_client.dart';
import 'package:soldout/demo/demo_login_page_service.dart';

/// The app with a make-believe server inside, for whoever has none to call.
Future<void> main() => startApp(
  AppConfig.demo(),
  network: DemoHttpClient(),
  loginPage: const DemoLoginPageService(),
);
