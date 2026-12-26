import 'package:soldout/data/services/login_page_service.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

import 'fake_keycloak.dart';

/// The person types the password in no time, or does what the test says.
class FakeLoginPageService implements LoginPageService {
  final opened = <SignInPage>[];

  Result<LoginCode?> answer = const Ok(FakeKeycloak.code);

  /// What came while the app was closed.
  Result<LoginCode?> late = const Ok(null);

  @override
  Future<Result<LoginCode?>> open(SignInPage page) async {
    opened.add(page);
    return answer;
  }

  @override
  Future<Result<LoginCode?>> resume() async => late;
}
