import 'package:flutter/foundation.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/session.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

/// Lets in whoever knocks, unless the test says otherwise.
class FakeSessionRepository({Session? whoIsIn}) implements SessionRepository {
  static const ana = Session(name: 'Ana Souza', email: 'ana@example.com');

  @override
  final ValueNotifier<Session?> session = ValueNotifier(whoIsIn);

  final opened = <SignInPage>[];
  Result<bool> answer = const Ok(true);

  /// Holds the person at the page until it completes.
  Future<void>? delay;

  @override
  Future<Result<bool>> signIn(SignInPage page) async {
    opened.add(page);
    await delay;
    if (answer case Ok(value: true)) session.value = ana;
    return answer;
  }

  @override
  Future<void> signOut() async => session.value = null;
}
