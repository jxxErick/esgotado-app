/// Why there is no value. Each kind asks the screen for something different, so
/// a new one breaks every `switch` that has not thought of it.
///
/// It goes from hand to hand inside a `Result`. It is only thrown where there
/// is no room for one, between the clients of `data/services/http`.
sealed class const Failure() implements Exception {
  /// Whether the server looked at what was asked for, and said no. Any other
  /// failure says nothing of a request that went before it.
  bool get isRefusal => switch (this) {
    ServerFailure(:final status) => status < 500 && status != 429,
    _ => false,
  };
}

/// A read never reached the server: show what is saved.
final class const OfflineFailure() extends Failure;

/// A write left and no answer came back. It may have worked: ask the server
/// before trying again.
final class const NoAnswerFailure() extends Failure;

/// The server answered with a problem, in words ready to show.
final class const ServerFailure({
  required final int status,
  required final String type,
  required final String title,
  required final String detail,

  /// What is wrong with each field that was sent.
  final Map<String, String> fields = const {},

  /// What came along with the problem, like the `holdId` of `active-hold`.
  final Map<String, Object?> extras = const {},
}) extends Failure {
  static const _prefix = 'urn:soldout:problem:';

  /// `failure.isA('seat-unavailable')` instead of comparing whole URNs.
  bool isA(String name) => type == '$_prefix$name';
}

/// The answer came, and the phone did not keep it. It may be out of room.
final class const NotKeptFailure() extends Failure;

/// The login is over for good: sign in, and come back to the same place.
final class const SessionEndedFailure() extends Failure;

/// The page of the login did not open, or what it gave was not accepted.
final class const SignInFailure() extends Failure;
