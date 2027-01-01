import 'package:integration_test/integration_test.dart';

import 'app_died.dart';
import 'at_the_gate.dart';
import 'login_on_iphone.dart';
import 'notice_on_iphone.dart';
import 'whole_purchase.dart';
import 'without_internet.dart';

/// The journeys of docs/mobile/04-code-standards.md, section 6, on the phone
/// that is on. All of them in one file, for the app to be built only once:
///
///     fvm flutter test integration_test --flavor demo -d emulator-5554
void main() {
  // The app draws by itself, as it does for anybody. The test only looks.
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      .fullyLive;
  wholePurchase();
  withoutInternet();
  appDied();
  atTheGate();
  loginOnIphone();
  noticeOnIphone();
}
