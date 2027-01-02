import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/seat_words.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';
import 'package:soldout/ui/features/seats/view_models/seats_state.dart';

/// The seats that the person chose or has already or, without any, what there
/// is to know before choosing.
class const ChoiceWords({
  required final SeatsState state,
  required final EventSituation situation,

  /// Null while the person changes the seats of it for others.
  required final Hold? hold,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final hold = this.hold;
    final words = _words(context);
    return SaidOnce(
      // The rest changes under the finger of the person, who knows of it.
      news: hold?.id,
      child: hold != null
          ? words
          : SaidOnce(
              // But for the last seat, that others take and give back.
              news: situation == .soldOut,
              flickers: true,
              opening: situation == .soldOut ? 'Esgotado' : null,
              child: words,
            ),
    );
  }

  Widget _words(BuildContext context) {
    final hold = this.hold;
    final sector = state.sector?.name;
    final (title, detail) = switch (situation) {
      _ when hold != null => (hold.seats.wordsIn(sector), hold.deadlineWords),
      .open when state.chosen.isEmpty => (
        'Escolha seus assentos',
        'Até ${state.event?.maxSeatsPerOrder} por pedido',
      ),
      .open => (state.chosen.wordsIn(sector), state.total?.words),
      .hasLine => (
        switch (state.spot) {
          PlaceInLine(:final turnAt) =>
            'Sua vez por volta das ${turnAt.hourWords}',
          _ => null,
        },
        'Você escolhe os assentos na sua vez.',
      ),
      .soldOut => (null, 'Se alguém desistir, o lugar volta a aparecer aqui.'),
      .over => (null, 'Este evento já começou.'),
    };
    return Column(
      crossAxisAlignment: .start,
      children: [
        if (title != null) Text(title, style: AppText.bodyOf(context).strong),
        if (detail != null) Text(detail, style: AppText.supportOf(context)),
      ],
    );
  }
}
