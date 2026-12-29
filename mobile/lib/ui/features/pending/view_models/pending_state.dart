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
}) with _$PendingState;
