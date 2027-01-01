import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/sign_in_page.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_confirm.dart';
import 'package:soldout/ui/core/widgets/alarms_sheet.dart';
import 'package:soldout/ui/core/widgets/attention.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';
import 'package:soldout/ui/core/widgets/tab_page.dart';
import 'package:soldout/ui/features/account/view_models/account_view_model.dart';
import 'package:soldout/ui/features/account/views/demo_note.dart';
import 'package:soldout/ui/features/account/views/notice_switches.dart';
import 'package:soldout/ui/features/account/views/sign_in_area.dart';
import 'package:soldout/ui/features/account/views/sign_out_area.dart';

/// Who is in, or the way in.
class const AccountScreen({
  required final AccountViewModel viewModel,

  /// The switch for the internet of the demo. The real app has none.
  required final ValueNotifier<bool>? demoInternet,

  /// Nor a line that goes faster when asked to.
  required final VoidCallback? onHurryDemoLines,

  /// Nor somebody else to be, at a touch: who buys, or who is at the gate.
  required final VoidCallback? onChangeDemoPerson,
  required final String version,
  required final VoidCallback onSeeOrders,
  required final VoidCallback onSeeLicenses,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Attention(
    tellsAtFirst: true,
    onBack: viewModel.resume,
    child: ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => _page(context),
    ),
  );

  Widget _page(BuildContext context) {
    final session = viewModel.state.session;
    return TabPage(
      title: session?.name ?? 'Conta',
      footer: session == null
          ? null
          : SignOutArea(onSignOut: () => unawaited(_signOut(context))),
      children: [
        if (session?.email case final email?) ...[
          Text(email, style: AppText.supportOf(context)),
          const SizedBox(height: AppSpacing.xl),
        ],
        if (demoInternet case final internet?) ...[
          DemoNote(
            internet: internet,
            onHurryLines: viewModel.state.isInLine ? onHurryDemoLines : null,
            isAtGate: session?.worksAtGate ?? false,
            onChangePerson: onChangeDemoPerson,
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
        if (session == null)
          SignInArea(
            isDemo: demoInternet != null,
            opened: viewModel.state.opened,
            failure: viewModel.state.failure,
            onOpen: _open,
          )
        else ...[
          RuledList(isClosed: true, children: [_orders()]),
          const SizedBox(height: AppSpacing.xl),
          _notices(context),
        ],
        const SizedBox(height: AppSpacing.xl),
        RuledList(
          isClosed: true,
          children: [
            ListRow(label: 'Versão', value: version, onTap: null),
            ListRow(label: 'Licenças', icon: .next, onTap: onSeeLicenses),
          ],
        ),
      ],
    );
  }

  Widget _orders() {
    final unpaid = viewModel.state.unpaid;
    return ListRow(
      label: 'Meus pedidos',
      value: unpaid == 0 ? null : '$unpaid esperando o Pix',
      icon: .next,
      onTap: onSeeOrders,
    );
  }

  Widget _notices(BuildContext context) => NoticeSwitches(
    switches: [
      (
        kind: .turn,
        status: viewModel.state.turnNotice,
        onChanged: (isOn) => unawaited(_setTurnNotice(context, isOn: isOn)),
      ),
      (
        kind: .eventDay,
        status: viewModel.state.eventDayNotice,
        onChanged: (isOn) =>
            unawaited(viewModel.setEventDayNotice.execute(isOn)),
      ),
    ],
    onOpenSettings: viewModel.openNoticeSettings,
  );

  /// Android has a second permission for this one, on a page of the settings.
  Future<void> _setTurnNotice(
    BuildContext context, {
    required bool isOn,
  }) async {
    await viewModel.setTurnNotice.execute(isOn);
    if (!context.mounted || viewModel.state.turnNotice != .late) return;
    if (await explainAlarms(context)) await viewModel.askToBeOnTime.execute();
  }

  void _open(SignInPage page) => unawaited(viewModel.signIn.execute(page));

  Future<void> _signOut(BuildContext context) async {
    final tickets = viewModel.ticketsAtStake;
    if (tickets > 0 && !await _isSure(context, tickets)) return;
    await viewModel.signOut.execute();
    if (!context.mounted) return;
    showPassingNotice(context, 'Você saiu da conta neste aparelho.');
  }

  /// Without them there is nothing to ask: coming in again gives it all back.
  /// But at the door of a show there may be no internet to come in with.
  Future<bool> _isSure(BuildContext context, int tickets) {
    final theyLeave = tickets == 1
        ? 'O ingresso guardado sai'
        : 'Os $tickets ingressos guardados saem';
    return confirmFirst(
      context,
      title: 'Sair deste aparelho?',
      detail:
          '$theyLeave daqui também. Para abrir de novo, você vai precisar de '
          'internet e do seu login.',
      yes: 'Sair',
      no: 'Ficar',
    );
  }
}
