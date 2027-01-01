import 'package:soldout/data/services/login_page_service.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

/// In the demo there is no page to open, nor anything to type.
class const DemoLoginPageService() implements LoginPageService {
  @override
  Future<Result<LoginCode?>> open(SignInPage page) async =>
      Ok(DemoLogin.customer.code);

  @override
  Future<Result<LoginCode?>> resume() async => const Ok(null);
}
