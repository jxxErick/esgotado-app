import 'package:freezed_annotation/freezed_annotation.dart';

part 'session.freezed.dart';

/// Who is in.
@freezed
class const Session({
  required final String name,
  final String? email,

  /// Whether they read the tickets of who arrives. It only says what to show:
  /// the server makes sure of it again at every reading.
  final bool worksAtGate = false,
}) with _$Session;
