import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/ui/core/notice_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';
import 'package:soldout/ui/core/widgets/switch_row.dart';

typedef NoticeSwitch = ({
  NoticeKind kind,

  /// Null until it is known.
  NoticeStatus? status,
  ValueChanged<bool> onChanged,
});

/// What the phone may tell the person with the app closed. A switch is only on
/// when there will really be a notice.
class const NoticeSwitches({
  required final List<NoticeSwitch> switches,
  required final VoidCallback onOpenSettings,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: AppSpacing.md,
    children: [
      Lettering('Avisos', style: AppText.section, isTitle: true),
      RuledList(
        isClosed: true,
        children: [
          for (final (:kind, :status, :onChanged) in switches)
            SwitchRow(
              label: kind.words,
              support: status == .late
                  ? 'Sem a permissão de alarmes, pode atrasar 1 hora ou mais'
                  : kind.detail,
              isOn: status?.isComing,
              onChanged: onChanged,
            ),
        ],
      ),
      if (switches.any((it) => it.status == .blocked))
        AlertNote(
          kind: .problem,
          title: 'Os avisos estão bloqueados neste aparelho',
          detail: 'Para receber, libere os avisos do Esgotado nos ajustes.',
          actions: [
            ActionButton(
              label: 'Abrir os ajustes',
              kind: .secondary,
              onPressed: onOpenSettings,
            ),
          ],
        ),
    ],
  );
}
