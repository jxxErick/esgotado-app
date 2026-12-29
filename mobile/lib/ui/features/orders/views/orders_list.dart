import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/pull_to_refresh.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';
import 'package:soldout/ui/core/widgets/status_badge.dart';

/// The orders, one below the other. They are not tickets, and do not look like
/// them.
class const OrdersList({
  required final List<Order> orders,
  required final DateTime now,

  /// Why this list may be an old one.
  required final Failure? failure,
  required final bool isTryingAgain,
  required final RefreshCallback onRefresh,
  required final ValueChanged<Order> onOpen,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => PullToRefresh(
    onRefresh: onRefresh,
    child: PageMargins(
      builder: (context, margins) => ListView(
        // Even a short list can be pulled.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: margins.copyWith(
          bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (failure case final failure?) ...[
            const SizedBox(height: AppSpacing.lg),
            _mayBeOld(failure),
          ],
          RuledList(children: [for (final order in orders) _row(order)]),
        ],
      ),
    ),
  );

  Widget _row(Order order) {
    final (words, color) = switch (order.status) {
      .awaitingPayment => ('Aguardando pagamento', AppColors.amber),
      .confirmed => ('Confirmado', AppColors.green),
      .refused => ('Recusado', AppColors.red),
      .expired => ('Vencido', AppColors.inkSoft),
      .refunding => ('Estornando', AppColors.blue),
      .refunded => ('Estornado', AppColors.blue),
      .unknown => ('Sem informação', AppColors.inkSoft),
    };
    return ListRow(
      key: ValueKey(order.id),
      label: order.eventTitle,
      support: 'Pedido de ${order.createdAt.pastDayWords(now: now)}',
      value: order.total.words,
      badge: StatusBadge(words, color: color),
      icon: .next,
      onTap: () => onOpen(order),
    );
  }

  Widget _mayBeOld(Failure failure) {
    final (:title, :detail) = failure.words;
    return AlertNote(
      kind: failure is OfflineFailure ? .offline : .problem,
      title: title,
      detail: failure is OfflineFailure
          ? 'Os pedidos podem ter mudado desde a última vez.'
          : detail,
      actions: [
        ActionButton(
          label: 'Tentar de novo',
          kind: .secondary,
          working: isTryingAgain ? 'Tentando…' : null,
          onPressed: () => unawaited(onRefresh()),
        ),
      ],
    );
  }
}
