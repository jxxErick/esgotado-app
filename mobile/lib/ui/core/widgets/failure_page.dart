import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';

/// In the place of what the screen would show: why it is not there. What does
/// not exist, or is of somebody else, will be the same the second time.
class const FailurePage({
  required final Failure failure,
  required final bool isTryingAgain,
  required final VoidCallback onTryAgain,
  required final VoidCallback onSeeEvents,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final (:title, :detail) = failure.words;
    return PageMargins(
      builder: (_, margins) => SingleChildScrollView(
        padding: margins.copyWith(top: AppSpacing.lg, bottom: AppSpacing.xl),
        child: AlertNote(
          kind: failure is OfflineFailure ? .offline : .problem,
          title: title,
          detail: detail,
          actions: [_wayOut()],
        ),
      ),
    );
  }

  Widget _wayOut() => switch (failure) {
    ServerFailure(status: 403 || 404) => ActionButton(
      label: 'Ver eventos',
      onPressed: onSeeEvents,
    ),
    _ => ActionButton(
      label: 'Tentar de novo',
      working: isTryingAgain ? 'Tentando…' : null,
      onPressed: onTryAgain,
    ),
  };
}
