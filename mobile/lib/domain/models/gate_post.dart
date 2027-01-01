import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/check_in_event.dart';

part 'gate_post.freezed.dart';

/// Where a phone reads tickets: an event, and one of its gates.
@freezed
class const GatePost({
  required final CheckInEvent event,

  /// The name that whoever works there gave to it.
  required final String gate,
}) with _$GatePost;
