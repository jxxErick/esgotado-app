import 'package:material_ui/material_ui.dart';
import 'package:soldout/demo/demo_bank.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';

/// The app of the bank, for whoever buys in the demo. It has the colors of the
/// one of the site, and the looks of another app: this is not the store.
class const DemoBankPage({
  required final DemoBank bank,
  required final String chargeId,
  super.key,
}) extends StatefulWidget {
  @override
  State<DemoBankPage> createState() => _DemoBankPageState();
}

class _DemoBankPageState extends State<DemoBankPage> {
  void _pay() => setState(() => widget.bank.pay(widget.chargeId));

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final charge = widget.bank.find(widget.chargeId);
    final status = charge?.status ?? DemoChargeStatus.over;
    final amount = charge?.amount.words;
    return Scaffold(
      backgroundColor: _Colors.page,
      appBar: AdaptiveBar(
        title: 'Banco Simulado',
        paper: _Colors.night,
        isEnd: true,
        onBack: _close,
      ),
      body: PageMargins(
        column: 480,
        builder: (_, margins) => CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: SaidOnce(
                news: status,
                child: _Amount(
                  status: status,
                  amount: amount,
                  margins: margins,
                ),
              ),
            ),
            SliverPadding(
              padding: margins.copyWith(top: AppSpacing.lg),
              sliver: SliverList.list(
                children: [
                  const _Detail('Para', 'Esgotado Ingressos'),
                  if (charge case (:final expiresAt, amount: _, status: .open))
                    _Detail('Vence', 'às ${expiresAt.hourWords}'),
                ],
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: SafeArea(
                top: false,
                left: false,
                right: false,
                minimum: margins.copyWith(
                  top: AppSpacing.xl,
                  bottom: AppSpacing.lg,
                ),
                child: Align(
                  alignment: .bottomCenter,
                  child: status == .open
                      ? _Button('Pagar $amount', onPressed: _pay)
                      : _Button('Voltar para o Esgotado', onPressed: _close),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What is going on, and how much it is.
class const _Amount({
  required final DemoChargeStatus status,
  required final String? amount,
  required final EdgeInsets margins,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final white = AppText.bodyOf(context).copyWith(color: _Colors.card);
    return ColoredBox(
      color: _Colors.night,
      child: Padding(
        padding: margins.copyWith(top: AppSpacing.sm, bottom: AppSpacing.xl),
        child: Column(
          crossAxisAlignment: .start,
          spacing: AppSpacing.xs,
          children: [
            Text(switch (status) {
              .open => 'Pagar com Pix',
              .paid => 'Pix enviado',
              .over => 'Este Pix venceu',
            }, style: white),
            if (amount case final amount?)
              FittedBox(
                fit: .scaleDown,
                child: Text(
                  amount,
                  style: white.copyWith(fontSize: 36, fontWeight: .w800),
                ),
              ),
            Text(switch (status) {
              .open => 'É uma demonstração: nenhum dinheiro de verdade.',
              .paid => 'Pode voltar: o pedido se confirma sozinho.',
              .over => 'Nada foi cobrado.',
            }, style: AppText.supportOf(context).copyWith(color: _Colors.mint)),
          ],
        ),
      ),
    );
  }
}

class const _Detail(final String name, final String value)
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final body = AppText.bodyOf(context).copyWith(color: _Colors.ink);
    return MergeSemantics(
      child: Padding(
        padding: const .symmetric(vertical: AppSpacing.sm),
        child: Wrap(
          alignment: .spaceBetween,
          spacing: AppSpacing.lg,
          children: [
            Text(name, style: body.copyWith(color: _Colors.soft)),
            Text(value, style: body.strong),
          ],
        ),
      ),
    );
  }
}

class const _Button(final String label, {required final VoidCallback onPressed})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    width: .infinity,
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: _Colors.green,
        foregroundColor: _Colors.card,
        minimumSize: const Size.square(AppSizes.button),
        shape: const RoundedRectangleBorder(borderRadius: .all(.circular(14))),
        textStyle: AppText.bodyOf(context).strong,
      ),
      onPressed: onPressed,
      child: Text(label, textAlign: .center),
    ),
  );
}

abstract final class _Colors {
  static const night = Color(0xff0f3d3e);
  static const green = Color(0xff0f6b5c);
  static const mint = Color(0xffc4e4dc);
  static const page = Color(0xfff7faf9);
  static const card = Color(0xffffffff);
  static const ink = Color(0xff10201f);
  static const soft = Color(0xff52615f);
}
