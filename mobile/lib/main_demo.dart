import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/start_app.dart';

/// The app with a make-believe server inside, for whoever has none to call.
Future<void> main() => startApp(AppConfig.demo());
