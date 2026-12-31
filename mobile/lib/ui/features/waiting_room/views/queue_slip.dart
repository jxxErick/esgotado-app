import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/page_margins.dart';
import 'package:soldout/ui/core/widgets/ticket_half.dart';
import 'package:soldout/ui/features/waiting_room/view_models/waiting_room_state.dart';
import 'package:soldout/ui/features/waiting_room/views/line_wait.dart';
import 'package:soldout/ui/features/waiting_room/views/place_number.dart';
import 'package:soldout/ui/features/waiting_room/views/turn_hour.dart';

/// The number that a person takes when they come in: a white paper with their
/// place, and the hour of the turn on its stub.
class const QueueSlip({
  required final WaitingRoomState state,

  /// The hour of the server.
  required final DateTime Function() now,

  /// What the phone does about the turn at the place that it is given.
  required final Widget Function(PlaceInLine place) noticeOf,
  super.key,
}) extends StatelessWidget {
  static const _side = EdgeInsets.symmetric(horizontal: 22);
  static const _titleSize = 25.0;

  @override
  Widget build(BuildContext context) => PageMargins(
    builder: (context, margins) => CustomScrollView(
      slivers: [
        if ((state.spot, state.failure) case (
          final PlaceInLine place,
          final failure?,
        ))
          SliverPadding(
            padding: margins.copyWith(
              top: AppSpacing.sm,
              bottom: AppSpacing.md,
            ),
            sliver: SliverToBoxAdapter(child: _lastWord(place, failure)),
          ),
        SliverPadding(
          padding: margins,
          sliver: SliverToBoxAdapter(
            child: TicketHalf(
              color: .white,
              tear: .down,
              child: _body(context),
            ),
          ),
        ),
        // All that is left of the page, or what the words need.
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: margins.copyWith(
              bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
            ),
            child: TicketHalf(
              color: .white,
              tear: .up,
              hasDashes: true,
              child: Padding(
                padding: _side.copyWith(top: 20, bottom: 20),
                child: _stub(context),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _body(BuildContext context) => Padding(
    padding: _side.copyWith(top: 22, bottom: 28),
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: AppSpacing.md,
      children: [
        if (state.title case final title?)
          Lettering(
            title,
            style: AppText.section.copyWith(fontSize: _titleSize),
            isTitle: true,
          ),
        if (state.startsAt case final startsAt?)
          Text(
            startsAt.whenWords(now: now()),
            style: AppText.bodyOf(context)
                .copyWith(color: TicketColor.white.support),
          ),
        const SizedBox.shrink(),
        switch (state.spot) {
          final PlaceInLine place => PlaceNumber(place: place),
          _ => LineWait(isJoining: state.isJoining),
        },
      ],
    ),
  );

  Widget _stub(BuildContext context) => switch (state.spot) {
    final PlaceInLine place => TurnHour(
      place: place,
      now: now,
      meanwhile: noticeOf(place),
    ),
    _ => Center(
      child: Text(
        'A hora da sua vez aparece aqui.',
        textAlign: .center,
        style: AppText.supportOf(context),
      ),
    ),
  };

  /// The number is still the one of before, and says of when it is.
  Widget _lastWord(PlaceInLine place, Failure failure) {
    final isOffline = failure is OfflineFailure;
    return AlertNote(
      kind: isOffline ? .offline : .problem,
      title: isOffline ? 'Sem internet' : 'O servidor não respondeu',
      detail:
          'Este número é das ${place.heardAt.hourWords}. Seu lugar continua '
          'guardado.',
    );
  }
}
