import 'package:soldout/domain/models/failure.dart';

/// An answer that can go wrong: the value, or the reason there is none.
sealed class const Result<T>();

final class const Ok<T>(final T value) extends Result<T>;

final class const Failed<T>(final Failure failure) extends Result<T>;
