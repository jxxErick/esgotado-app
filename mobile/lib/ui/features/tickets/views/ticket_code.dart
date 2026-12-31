import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/ticket.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/qr_drawing.dart';
import 'package:soldout/ui/features/tickets/views/ticket_words.dart';

/// What the gate reads, as large as the paper lets it be. It is still there
/// after the entry: whoever is at the gate may need to read it again.
class const TicketCode({required final Ticket ticket, super.key})
    extends StatelessWidget {
  /// A camera reads this at an arm's length. With less room the page scrolls.
  static const _least = 200.0;

  /// More than this only makes the arm go further.
  static const _most = 400.0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (ticket.entryWords case final words?)
        Semantics(
          container: true,
          child: Lettering(words, style: AppText.posterDate),
        ),
      Expanded(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _least),
          // It takes the room that there is, and asks for none.
          child: Stack(
            children: [
              Positioned.fill(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _most),
                    child: QrDrawing(
                      data: ticket.code,
                      label: 'QR code do ingresso',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
