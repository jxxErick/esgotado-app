import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/network.dart';
import 'package:soldout/config/start_app.dart';
import 'package:soldout/data/services/login_page_service.dart';

Future<void> main() {
  final config = AppConfig.fromEnvironment();
  return startApp(
    config,
    network: openNetwork(),
    loginPage: LoginPageService(siteUrl: config.siteUrl),
  );
}
