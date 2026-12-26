import 'package:freezed_annotation/freezed_annotation.dart';

part 'session.freezed.dart';

/// Who is in.
@freezed
class const Session({required final String name, final String? email})
    with _$Session;
