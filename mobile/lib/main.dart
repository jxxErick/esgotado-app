import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/start_app.dart';

Future<void> main() => startApp(AppConfig.fromEnvironment());
