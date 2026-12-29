import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/features/orders/views/order_summary.dart';

/// An order that did not end in tickets: why, where the money is, and what to
/// do now.
class const OrderOverPage({
  required final Order order,
  required final VoidCallback onChooseAgain,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => PageMargins(
    builder: (context, margins) => ListView(
      padding: margins.copyWith(top: AppSpacing.lg, bottom: AppSpacing.xl),
      children: [
        OrderSummary(order: order),
        const SizedBox(height: AppSpacing.lg),
        _note(),
      ],
    ),
  );

  Widget _note() {
    final isOne = order.seats.length == 1;
    final backOnSale = isOne
        ? 'O assento voltou à venda.'
        : 'Os assentos voltaram à venda.';
    final wereBack = isOne
        ? 'O assento já tinha voltado'
        : 'Os assentos já tinham voltado';
    final (kind, title, detail, action) = switch (order.status) {
      .refused => (
        AlertKind.problem,
        'O banco recusou o pagamento',
        backOnSale,
        'Tentar de novo',
      ),
      .expired => (
        AlertKind.problem,
        'O prazo para pagar acabou',
        backOnSale,
        'Escolher de novo',
      ),
      .refunding => (
        AlertKind.info,
        'O pagamento chegou depois do prazo',
        '$wereBack à venda, então o dinheiro está voltando para você.',
        'Escolher de novo',
      ),
      .refunded => (
        AlertKind.info,
        'Dinheiro devolvido',
        'O pagamento tinha chegado depois do prazo.',
        'Escolher de novo',
      ),
      // The first two have a page of their own.
      .awaitingPayment || .confirmed || .unknown => (
        AlertKind.info,
        'Este app não conhece a situação do pedido',
        'Atualize o app, ou veja o pedido no site.',
        null,
      ),
    };
    return AlertNote(
      kind: kind,
      title: title,
      detail: detail,
      isNews: true,
      actions: [
        if (action != null)
          ActionButton(label: action, onPressed: onChooseAgain),
      ],
    );
  }
}
