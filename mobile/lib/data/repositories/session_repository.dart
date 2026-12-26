import 'package:soldout/data/repositories/session_reader.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

/// Who is in, and the way in and out.
abstract interface class SessionRepository implements SessionReader {
  /// Opens the page of the login on top of the app, and comes back to the same
  /// place. False when the person gives up on it.
  Future<Result<bool>> signIn(SignInPage page);

  /// Nothing of the person stays on this phone.
  Future<void> signOut();
}
