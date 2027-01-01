import 'package:flutter/foundation.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/session.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

/// Lets in whoever knocks, unless the test says otherwise.
class FakeSessionRepository({Session? whoIsIn}) implements SessionRepository {
  static const ana = Session(name: 'Ana Souza', email: 'ana@example.com');

  /// Reads the tickets of who arrives.
  static const paula = Session(
    name: 'Paula Portaria',
    email: 'portaria@example.com',
    worksAtGate: true,
  );

  @override
  final ValueNotifier<Session?> session = ValueNotifier(whoIsIn);

  final opened = <SignInPage>[];
  Result<bool> answer = const Ok(true);

  /// Holds the person at the page until it completes.
  Future<void>? delay;

  /// What the server says of who is in, when it is asked again.
  Session? Function(Session?) renewed = (session) => session;
  int timesRenewed = 0;

  @override
  Future<Result<bool>> signIn(SignInPage page) async {
    opened.add(page);
    await delay;
    if (answer case Ok(value: true)) session.value = ana;
    return answer;
  }

  @override
  Future<void> renew() async {
    timesRenewed++;
    session.value = renewed(session.value);
  }

  @override
  Future<void> signOut() async => session.value = null;
}
