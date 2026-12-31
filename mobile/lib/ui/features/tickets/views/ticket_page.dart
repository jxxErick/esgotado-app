import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/ticket.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/ticket_half.dart';
import 'package:soldout/ui/features/tickets/views/ticket_code.dart';
import 'package:soldout/ui/features/tickets/views/ticket_seat.dart';

/// One ticket, with the whole page for it. The code comes first: on a short
/// phone the seat gives it some room, and on one that is lying down the two go
/// side by side.
class const TicketPage({
  required final Ticket ticket,
  required final EventTickets event,
  required final DateTime now,
  super.key,
}) extends StatelessWidget {
  static const _inside = 20.0;

  /// What the seat and the words take, at their best.
  static const _rest = 300.0;

  @override
  Widget build(BuildContext context) => PageMargins(
    builder: (_, margins) => Padding(
      padding: margins,
      child: LayoutBuilder(
        builder: (context, room) => room.maxWidth > room.maxHeight
            ? _lyingDown(context, code: min(room.maxHeight, room.maxWidth / 2))
            : _standing(context, isShort: _isShort(room)),
      ),
    ),
  );

  /// Not enough for the code to be as wide as the paper, and all the rest.
  static bool _isShort(BoxConstraints room) =>
      room.maxHeight - min(room.maxWidth, TicketCode.most) < _rest;

  Widget _standing(BuildContext context, {required bool isShort}) {
    final inside = isShort ? AppSpacing.md : _inside;
    return CustomScrollView(
      primary: false,
      slivers: [
        SliverToBoxAdapter(
          child: TicketHalf(
            color: .white,
            tear: .down,
            child: Padding(
              padding: .all(inside),
              child: _seat(isSmall: isShort),
            ),
          ),
        ),
        // All that is left of the page, or what the words need.
        SliverFillRemaining(
          hasScrollBody: false,
          child: TicketHalf(
            color: _stubColor,
            tear: .up,
            hasDashes: true,
            child: Padding(
              padding: .symmetric(vertical: inside),
              child: Column(
                spacing: AppSpacing.sm,
                children: [
                  Expanded(child: TicketCode(ticket: ticket)),
                  Padding(
                    padding: const .symmetric(horizontal: _inside),
                    child: _foot(context, color: _stubColor, isCentered: true),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _lyingDown(BuildContext context, {required double code}) => Row(
    // The stub is painted first, and goes a little under the other half.
    textDirection: .rtl,
    crossAxisAlignment: .stretch,
    children: [
      SizedBox(
        width: code,
        child: TicketHalf(
          color: _stubColor,
          tear: .left,
          hasDashes: true,
          child: Padding(
            padding: const .symmetric(vertical: AppSpacing.sm),
            child: TicketCode(ticket: ticket),
          ),
        ),
      ),
      Expanded(
        child: TicketHalf(
          color: .white,
          tear: .right,
          child: SingleChildScrollView(
            primary: false,
            padding: const .all(_inside),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: AppSpacing.lg,
              children: [
                _seat(),
                _foot(context, color: .white, isCentered: false),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  TicketColor get _stubColor => ticket.status == .used ? .black : .white;

  Widget _seat({bool isSmall = false}) =>
      TicketSeat(ticket: ticket, isOver: event.isOverAt(now), isSmall: isSmall);

  Widget _foot(
    BuildContext context, {
    required TicketColor color,
    required bool isCentered,
  }) {
    final needsDocument =
        ticket.type == .half && ticket.status != .used && !event.isOverAt(now);
    return Semantics(
      container: true,
      child: Text(
        [
          '${event.startsAt.nearWhenWords(now: now)}, ${event.venueName}',
          if (needsDocument) 'Leve o documento da meia-entrada.',
        ].join('\n'),
        textAlign: isCentered ? .center : .start,
        style: AppText.supportOf(context).copyWith(color: color.support),
      ),
    );
  }
}
