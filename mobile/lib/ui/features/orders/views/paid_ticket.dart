import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/poster_date.dart';
import 'package:soldout/ui/core/widgets/poster_title.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';
import 'package:soldout/ui/core/widgets/ticket_paper.dart';
import 'package:soldout/ui/features/orders/views/order_words.dart';

/// What was bought, as one ticket: the poster, and the seats on its stub.
class const PaidTicket({
  required final Order order,
  required final DateTime now,
  required final bool isNews,
  required final Animation<double> tearing,
  super.key,
}) extends StatelessWidget {
  /// As they were drawn. A phone with less room gets what the words need, for
  /// the stub to be in sight when it falls.
  static const _posterHeight = 402.0;
  static const _stubHeight = 172.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final hasRoom = room.maxHeight > _posterHeight + _stubHeight;
      return PageMargins(
        builder: (context, margins) => SingleChildScrollView(
          // A corner of the stub goes a little further down than its place.
          padding: margins.copyWith(bottom: AppSpacing.md),
          child: TearingTicket(
            tearing: tearing,
            body: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: hasRoom ? _posterHeight : 0,
              ),
              child: _poster(context),
            ),
            stub: ConstrainedBox(
              constraints: BoxConstraints(minHeight: hasRoom ? _stubHeight : 0),
              child: _stub(context),
            ),
          ),
        ),
      );
    },
  );

  Widget _poster(BuildContext context) => Padding(
    padding: const .fromLTRB(20, 20, 20, AppSpacing.xl),
    child: Column(
      mainAxisAlignment: .spaceBetween,
      crossAxisAlignment: .stretch,
      spacing: AppSpacing.lg,
      children: [
        Column(
          crossAxisAlignment: .stretch,
          spacing: AppSpacing.lg,
          children: [
            SaidOnce(
              news: isNews ? order.id : null,
              isSaidAtFirst: true,
              child: Row(
                spacing: AppSpacing.sm,
                children: [
                  const AdaptiveIcon(.chosen),
                  Flexible(
                    child: Text(
                      'Pagamento aprovado',
                      style: AppText.bodyOf(context).strong,
                    ),
                  ),
                ],
              ),
            ),
            PosterTitle(order.eventTitle, isPage: true),
          ],
        ),
        PosterDate(order.startsAt, now: now),
      ],
    ),
  );

  Widget _stub(BuildContext context) {
    final count = order.seats.length;
    final body = AppText.bodyOf(context);
    return Padding(
      padding: const .symmetric(horizontal: 20, vertical: AppSpacing.lg),
      child: Column(
        mainAxisAlignment: .center,
        crossAxisAlignment: .start,
        spacing: AppSpacing.md,
        children: [
          Lettering(
            count == 1 ? '1 ingresso' : '$count ingressos',
            style: AppText.stubTitle,
            isTitle: true,
          ),
          for (final MapEntry(key: row, value: seats)
              in order.seats.byRow.entries)
            Semantics(
              container: true,
              child: Text.rich(
                TextSpan(
                  text: '$row\n',
                  children: [
                    TextSpan(
                      text: seats,
                      style: const TextStyle(color: AppColors.inkSoft),
                    ),
                  ],
                ),
                style: body,
              ),
            ),
        ],
      ),
    );
  }
}
