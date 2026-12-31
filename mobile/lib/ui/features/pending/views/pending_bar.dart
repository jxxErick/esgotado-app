import 'dart:async';

import 'package:flutter/services.dart';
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
}) extends StatefulWidget {
  @override
  State<PendingBar> createState() => _PendingBarState();
}

class _PendingBarState extends State<PendingBar> {
  PendingViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_onNews);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onNews);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Attention(
    onGone: _viewModel.pause,
    onBack: _viewModel.resume,
    child: ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => AnimatedSize(
        duration: AppMotion.change,
        alignment: .topCenter,
        child: switch (_viewModel.state) {
          PendingState(over: final over?) => _over(over),
          PendingState(items: [final first, ...final others]) => _running(
            first,
            others: others.length,
            onTap: () => others.isEmpty
                ? widget.onOpen(first)
                : unawaited(_showAll(context)),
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
    now: () => _viewModel.now,
    builder: (_, left) {
      // In a line it is not the time that ends.
      final running = item.kind == .line ? null : left;
      return PendingStrip(
        icon: switch (item.kind) {
          .hold || .pass || .line => .tickets,
          .pix || .card => .bank,
        },
        words: item.wordsWith(left),
        detail: item.detailWith(left),
        left: running,
        place: item.place,
        others: others,
        // Who opens the app again hears what was left halfway.
        news: (item.id, item.kind, running?.warning),
        isSaidAtFirst: true,
        onTap: onTap,
      );
    },
  );

  Widget _over(PendingEnd end) => PendingStrip(
    icon: end.outcome == .paid ? .chosen : .info,
    words: end.words,
    detail: end.item.eventTitle,
    news: end,
    isSaidAtFirst: true,
    onTap: () => widget.onOpen(end.item),
  );

  Future<void> _showAll(BuildContext context) => showPaperSheet<void>(
    context,
    sheet: (_) => PendingSheet(viewModel: _viewModel, onOpen: widget.onOpen),
  );

  /// The strip changes by itself, and may not be what the person looks at.
  void _onNews() {
    if (!_viewModel.state.hasTurnCome) return;
    _viewModel.turnTold();
    unawaited(HapticFeedback.successNotification());
  }
}
