import 'package:flutter/foundation.dart';
import 'package:soldout/domain/models/session.dart';

/// Tells who is in, to whoever only wants to know.
abstract interface class SessionReader {
  /// Null when nobody is.
  ValueListenable<Session?> get session;
}
