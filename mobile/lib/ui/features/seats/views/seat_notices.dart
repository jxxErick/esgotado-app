import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/seat_notice.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/features/seats/view_models/seats_view_model.dart';
import 'package:soldout/ui/features/seats/views/open_hold_sheet.dart';
import 'package:soldout/ui/features/seats/views/seat_notice_words.dart';

/// Tells what happens to the seats while the screen is open, and asks when only
/// the person can say what comes next.
class const SeatNotices({
  required final SeatsViewModel viewModel,
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  @override
  State<SeatNotices> createState() => _SeatNoticesState();
}

class _SeatNoticesState extends State<SeatNotices> {
  SeatsViewModel get _viewModel => widget.viewModel;

  /// The open one, whose seats go without its name.
  String? get _sector => _viewModel.state.sector?.name;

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
  Widget build(BuildContext context) => widget.child;

  void _onNews() {
    final notice = _viewModel.state.notice;
    if (notice == null) return;
    _viewModel.noticeShown();
    if (notice is SeatsLost) unawaited(HapticFeedback.warningNotification());
    if (notice is TurnCame) unawaited(HapticFeedback.successNotification());
    if (notice case HoldFound(:final hold)) return unawaited(_offer(hold));
    if (notice.wordsIn(_sector) case final words?) {
      showPassingNotice(context, words);
    }
  }

  Future<void> _offer(Hold hold) async {
    final wantsChosen = await askWhichToKeep(
      context,
      hold,
      isOrdered: _viewModel.state.isOrdered,
      chosen: _viewModel.state.chosen,
      sector: _sector,
    );
    if (!mounted) return;
    switch (wantsChosen) {
      case true:
        await _viewModel.swap.execute();
      case false:
        _viewModel.giveUpChoice();
      case null:
        break;
    }
  }
}
