import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/domain/models/gate_post.dart';

part 'check_in_state.freezed.dart';

/// What came of a ticket, and when it was in front of the camera.
typedef Reading = ({CheckIn answer, DateTime at});

/// A gate at work.
@freezed
class const CheckInState({
  required final GatePost post,

  /// Waiting for the server. Meanwhile there is no [last] one: two good tickets
  /// in a row have to look like two, and nobody goes in with the answer of who
  /// came before.
  final bool isChecking = false,

  /// It stays until the next ticket.
  final Reading? last,
}) with _$CheckInState;
