import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';

/// In the place of an event: why it is not there. One that does not exist will
/// not exist the second time either.
class const EventFailurePage({
  required final Failure failure,
  required final bool isTryingAgain,
  required final VoidCallback onTryAgain,
  required final VoidCallback onSeeEvents,
  super.key,
}) extends StatelessWidget {
  static const _notFound = 404;

  @override
  Widget build(BuildContext context) {
    final (:title, :detail) = failure.words;
    return PageMargins(
      builder: (_, margins) => SingleChildScrollView(
        padding: margins,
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
    ServerFailure(status: _notFound) => ActionButton(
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
