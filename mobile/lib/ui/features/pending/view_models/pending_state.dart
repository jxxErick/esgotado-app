import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/pending_end.dart';
import 'package:soldout/domain/models/pending_item.dart';

part 'pending_state.freezed.dart';

@freezed
class const PendingState({
  /// What ends first comes first.
  final List<PendingItem> items = const [],

  /// What has just ended, for as long as it takes to read.
  final PendingEnd? over,

  /// A turn has just come. To be told once: whoever tells it gives it back
  /// with `turnTold()`.
  final bool hasTurnCome = false,
}) with _$PendingState;
