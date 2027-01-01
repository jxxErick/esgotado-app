import 'package:flutter/foundation.dart';
import 'package:soldout/data/repositories/session_reader.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

/// Who is in, and the way in and out.
abstract interface class SessionRepository implements SessionReader {
  /// Opens the page of the login on top of the app, and comes back to the same
  /// place. False when the person gives up on it.
  Future<Result<bool>> signIn(SignInPage page);

  /// Asks the server again who is in, and what they may do. [session] tells if
  /// it is another answer.
  Future<void> renew();

  /// Nothing of the person stays on this phone.
  Future<void> signOut();
}

/// The login in the middle of something else. [ValueChanged] hears when its
/// page opens, and when it closes.
extension SignInOnTheWay on SessionRepository {
  /// True at once for whoever is in already.
  Future<Result<bool>> comeIn({ValueChanged<bool>? onLogin}) async {
    if (session.value != null) return const Ok(true);
    onLogin?.call(true);
    final answer = await signIn(.signIn);
    onLogin?.call(false);
    return answer;
  }

  /// Does what only somebody who is in can do. A login that ends halfway takes
  /// another one, and what the person asked for goes on after it. Null when
  /// they give up on it.
  Future<Result<T?>> whenIn<T>(
    Future<Result<T>> Function() act, {
    required ValueChanged<bool> onLogin,
    bool isAgain = false,
  }) async {
    switch (await comeIn(onLogin: onLogin)) {
      case Ok(value: true):
        break;
      case Ok():
        return const Ok(null);
      case Failed(:final failure):
        return Failed(failure);
    }
    final answer = await act();
    if (answer case Failed(failure: SessionEndedFailure()) when !isAgain) {
      return await whenIn<T>(act, onLogin: onLogin, isAgain: true);
    }
    return answer;
  }
}
