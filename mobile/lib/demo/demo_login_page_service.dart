import 'package:soldout/data/services/login_page_service.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

/// In the demo there is no page to open, nor anything to type.
class DemoLoginPageService() implements LoginPageService {
  DemoLogin _next = .customer;

  /// Whoever comes in now works at the gate, and the ones after buy again.
  void callTheGate() => _next = .gate;

  @override
  Future<Result<LoginCode?>> open(SignInPage page) async {
    final who = _next;
    _next = .customer;
    return Ok(who.code);
  }

  @override
  Future<Result<LoginCode?>> resume() async => const Ok(null);
}
