import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/features/gate/views/qr_camera.dart';

/// In the place of the camera: why it sees nothing, and what to do about it.
class const CameraProblemPage({
  required final CameraProblem problem,
  required final VoidCallback onOpenSettings,
  required final VoidCallback onTryAgain,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final (:title, :detail) = _words;
    return PageMargins(
      builder: (_, margins) => SingleChildScrollView(
        padding: margins.copyWith(top: AppSpacing.lg, bottom: AppSpacing.xl),
        child: AlertNote(
          kind: .problem,
          title: title,
          detail: detail,
          actions: [
            ?switch (problem) {
              .denied => ActionButton(
                label: 'Abrir os ajustes',
                onPressed: onOpenSettings,
              ),
              .broken => ActionButton(
                label: 'Tentar de novo',
                onPressed: onTryAgain,
              ),
              .missing => null,
            },
          ],
        ),
      ),
    );
  }

  ({String title, String detail}) get _words => switch (problem) {
    .denied => (
      title: 'O app não pode usar a câmera',
      detail:
          'É com ela que se lê o QR dos ingressos. Libere a câmera nos '
          'ajustes do aparelho e volte para cá.',
    ),
    .missing => (
      title: 'Este aparelho não tem câmera',
      detail: 'Use outro aparelho para ler os ingressos.',
    ),
    .broken => (
      title: 'A câmera não abriu',
      detail:
          'Outro app pode estar usando a câmera. Feche os outros e tente de '
          'novo.',
    ),
  };
}
