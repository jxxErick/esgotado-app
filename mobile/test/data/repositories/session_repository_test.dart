import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

import '../../fakes/fake_session_repository.dart';

void main() {
  late FakeSessionRepository sessions;

  /// Whether the page of the login is open, at each change.
  late List<bool> logins;
  late List<Result<int>> answers;

  setUp(() {
    sessions = FakeSessionRepository();
    logins = [];
    answers = [];
  });

  Future<Result<int?>> ask() => sessions.whenIn(
    () async => answers.isEmpty ? const Ok(7) : answers.removeAt(0),
    onLogin: logins.add,
  );

  Matcher gives(int? value) =>
      isA<Ok<int?>>().having((answer) => answer.value, 'value', value);

  test('whoever is in just goes on', () async {
    sessions.session.value = FakeSessionRepository.ana;

    expect(await ask(), gives(7));
    expect(logins, isEmpty);
  });

  test('whoever is not comes in first', () async {
    expect(await ask(), gives(7));
    expect(logins, [true, false]);
    expect(sessions.opened, [SignInPage.signIn]);
  });

  test('and may give up on it', () async {
    sessions.answer = const Ok(false);

    expect(await ask(), gives(null));
    expect(logins, [true, false]);
  });

  test('or not manage to', () async {
    sessions.answer = const Failed(SignInFailure());

    expect(
      await ask(),
      isA<Failed<int?>>().having(
        (answer) => answer.failure,
        'failure',
        isA<SignInFailure>(),
      ),
    );
  });

  test('a login that ends halfway takes another one, and only one', () async {
    sessions.session.value = FakeSessionRepository.ana;
    answers.add(const Failed(SessionEndedFailure()));

    // The repository of the session is who learns that it is over.
    final asking = sessions.whenIn(() async {
      if (answers.isEmpty) return const Ok(7);
      sessions.session.value = null;
      return answers.removeAt(0);
    }, onLogin: logins.add);

    expect(await asking, gives(7));
    expect(logins, [true, false]);

    answers.addAll(const [
      Failed(SessionEndedFailure()),
      Failed(SessionEndedFailure()),
    ]);
    expect(await ask(), isA<Failed<int?>>());
    expect(answers, isEmpty);
  });
}
