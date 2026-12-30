import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/pending_end.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/ui/core/duration_words.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/core/widgets/countdown.dart';
import 'package:soldout/ui/core/widgets/paper_sheet.dart';
import 'package:soldout/ui/features/pending/view_models/pending_state.dart';
import 'package:soldout/ui/features/pending/view_models/pending_view_model.dart';
import 'package:soldout/ui/features/pending/views/pending_sheet.dart';
import 'package:soldout/ui/features/pending/views/pending_strip.dart';
import 'package:soldout/ui/features/pending/views/pending_words.dart';

/// What was left halfway, over the tabs: a touch goes back to it. There is one
/// at a time, the one that ends first.
class const PendingBar({
  required final PendingViewModel viewModel,
  required final ValueChanged<PendingItem> onOpen,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Attention(
    onGone: viewModel.pause,
    onBack: viewModel.resume,
    child: ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => AnimatedSize(
        duration: AppMotion.change,
        alignment: .topCenter,
        child: switch (viewModel.state) {
          PendingState(over: final over?) => _over(over),
          PendingState(items: [final first, ...final others]) => _running(
            first,
            others: others.length,
            onTap: () =>
                others.isEmpty ? onOpen(first) : unawaited(_showAll(context)),
          ),
          _ => const SizedBox(width: .infinity),
        },
      ),
    ),
  );

  Widget _running(
    PendingItem item, {
    required int others,
    required VoidCallback onTap,
  }) => Countdown(
    until: item.expiresAt,
    now: () => viewModel.now,
    builder: (_, left) => PendingStrip(
      icon: item.kind == .hold ? .tickets : .bank,
      words: item.wordsWith(left),
      detail: item.detailWith(left),
      left: left,
      others: others,
      // Who opens the app again hears what was left halfway.
      news: (item.id, left.warning),
      isSaidAtFirst: true,
      onTap: onTap,
    ),
  );

  Widget _over(PendingEnd end) => PendingStrip(
    icon: end.outcome == .paid ? .chosen : .info,
    words: end.words,
    detail: end.item.eventTitle,
    news: end,
    isSaidAtFirst: true,
    onTap: () => onOpen(end.item),
  );

  Future<void> _showAll(BuildContext context) => showPaperSheet<void>(
    context,
    sheet: (_) => PendingSheet(viewModel: viewModel, onOpen: onOpen),
  );
}
