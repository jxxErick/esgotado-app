import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/seat_notice.dart';
import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/domain/models/seat_view.dart';
import 'package:soldout/ui/features/seats/view_models/seats_state.dart';

import '../../../../fakes/some_events.dart';
import '../../../../fakes/some_seats.dart';
import '../../../../fakes/some_spots.dart';

void main() {
  final before = DateTime.utc(2027, 1, 10);

  SeatsState stateOf({
    EventDetails? event,
    List<NamedSeat> chosen = const [],
    Hold? hold,
    Map<String, SeatStatus> statuses = const {},
    SectorSeats? box,
    String? sectorId,
  }) => SeatsState(
    event: event ?? someDetails(),
    sectorId: sectorId,
    chosen: chosen,
    hold: hold,
    seats: LiveSeats(
      isLive: true,
      map: SeatMap(
        sectors: [
          box ?? wideSector('box'),
          wideSector('stalls', statuses: statuses),
        ],
      ),
    ),
  );

  Seat seat(String name, SeatStatus status) => Seat(
    id: 'stalls-$name',
    row: name[0],
    number: int.parse(name.substring(1)),
    status: status,
  );

  group('a seat is', () {
    final state = stateOf(chosen: [aSeat('C7')]);

    test('as the server has it, when it is nothing to the person', () {
      expect(state.situationOf(seat('A1', .available)), SeatSituation.free);
      expect(state.situationOf(seat('A1', .held)), SeatSituation.held);
      expect(state.situationOf(seat('A1', .sold)), SeatSituation.sold);
      // A status that came after this app is not one to count on.
      expect(state.situationOf(seat('A1', .unknown)), SeatSituation.sold);
    });

    test('chosen, and stays so while the server is asked for it', () {
      expect(state.situationOf(seat('C7', .available)), SeatSituation.chosen);
      expect(state.situationOf(seat('C7', .held)), SeatSituation.chosen);
    });

    test('kept for the person, and then the choice is out of sight', () {
      final state = stateOf(chosen: [aSeat('D1')], hold: someHold());

      expect(state.situationOf(seat('C7', .held)), SeatSituation.kept);
      expect(state.situationOf(seat('D1', .available)), SeatSituation.free);
      expect(state.mine, someHold().seats);
    });
  });

  group('there is a reason against', () {
    SeatNotice? reason(SeatsState state, Seat seat, {DateTime? now}) =>
        state.reasonAgainst(seat, now: now ?? before);

    final free = seat('C7', .available);

    test('nothing that is free, or chosen already', () {
      expect(reason(stateOf(), free), isNull);
      final full = stateOf(
        chosen: [aSeat('C5'), aSeat('C6'), aSeat('C7'), aSeat('C8')],
      );
      expect(reason(full, free), isNull);
    });

    test('a seat that somebody else has', () {
      for (final status in const <SeatStatus>[.held, .sold, .unknown]) {
        final taken = seat('C7', status);
        expect(
          reason(stateOf(), taken),
          isA<SeatTaken>().having((it) => it.seat, 'seat', taken),
        );
      }
    });

    test('one more than an order takes', () {
      final full = stateOf(
        chosen: [aSeat('D1'), aSeat('D2'), aSeat('D3'), aSeat('D4')],
      );

      expect(
        reason(full, free),
        isA<LimitReached>().having((it) => it.max, 'max', 4),
      );
    });

    test('one that is kept for the person, who should know until when', () {
      final hold = someHold();

      expect(
        reason(stateOf(hold: hold), seat('C7', .held)),
        isA<SeatKept>().having((it) => it.until, 'until', hold.expiresAt),
      );
    });

    test('any other, while there is a hold', () {
      expect(
        reason(stateOf(hold: someHold()), seat('D1', .available)),
        isA<ReleaseComesFirst>(),
      );
    });

    test('any other, while there is an order to pay', () {
      final ordered = stateOf(hold: someHold()).copyWith(isOrdered: true);

      expect(reason(ordered, seat('D1', .available)), isA<PaymentComesFirst>());
    });

    test('choosing before the turn', () {
      final event = someDetails(hasWaitingRoom: true);

      expect(reason(stateOf(event: event), free), isA<TurnComesFirst>());
    });

    test('choosing without a pass that is still good', () {
      final end = before.add(const Duration(minutes: 15));
      final state = stateOf(event: someDetails(hasWaitingRoom: true));
      SeatNotice? reasonWith(LineSpot spot, {DateTime? now}) =>
          reason(state.copyWith(spot: spot), free, now: now);

      expect(reasonWith(somePlace()), isA<TurnComesFirst>());
      expect(reasonWith(somePass(expiresAt: end)), isNull);
      expect(
        reasonWith(somePass(expiresAt: end), now: end),
        isA<TurnComesFirst>(),
      );
      expect(reasonWith(someLostTurn()), isA<TurnComesFirst>());
    });

    test('choosing after the show has started', () {
      expect(
        reason(stateOf(), free, now: someDetails().startsAt),
        isA<SalesOver>(),
      );
    });
  });

  group('a chosen seat is lost', () {
    test('as soon as somebody else has it', () {
      final state = stateOf(
        chosen: [aSeat('C6'), aSeat('C7'), aSeat('C8')],
        statuses: {'C7': .held, 'C8': .sold},
      );

      expect(state.lostSeats(awaited: const {}), [aSeat('C7'), aSeat('C8')]);
    });

    test('but not while it is on its way to be held', () {
      final state = stateOf(chosen: [aSeat('C7')], statuses: {'C7': .held});

      expect(state.lostSeats(awaited: {'stalls-C7'}), isEmpty);
    });

    test('and not before there is a map', () {
      expect(
        SeatsState(chosen: [aSeat('C7')]).lostSeats(awaited: const {}),
        isEmpty,
      );
    });
  });

  group('the best sector to open', () {
    test('is where the seats of the person are', () {
      expect(stateOf(chosen: [aSeat('C7')]).bestSectorId, 'stalls');
      expect(stateOf(hold: someHold()).bestSectorId, 'stalls');
    });

    test('is the first one with room', () {
      expect(stateOf().bestSectorId, 'box');
      expect(stateOf(box: someSector('box', [.sold])).bestSectorId, 'stalls');
    });

    test('is the first one, when there is no room at all', () {
      final event = someDetails();

      expect(SeatsState(event: event).bestSectorId, 'box');
      expect(const SeatsState().bestSectorId, isNull);
    });
  });

  test('the open sector is the one asked for, if there is such a one', () {
    expect(stateOf(sectorId: 'stalls').sector?.name, 'Cadeira Inferior');
    expect(stateOf(sectorId: 'stalls').sectorSeats?.sectorId, 'stalls');
    expect(stateOf(sectorId: 'another').sector?.id, 'box');
    expect(const SeatsState().sectorSeats, isNull);
  });

  test('adds up what the choice costs', () {
    final both = stateOf(
      chosen: [
        aSeat('A1', sector: 'box'),
        aSeat('C7'),
      ],
    );
    expect(both.total, const Money(50000));

    // Half a sum would be a wrong one.
    const noPrice = NamedSeat(id: 'x', sector: 'Pista', row: 'A', number: 1);
    expect(stateOf(chosen: [aSeat('C7'), noPrice]).total, isNull);
  });

  test('opens as the person left it, or as a list for who listens', () {
    const state = SeatsState(usualView: .map);
    expect(state.viewFor(isListening: false), SeatView.map);
    expect(state.viewFor(isListening: true), SeatView.list);

    final asked = state.copyWith(pickedView: .map);
    expect(asked.viewFor(isListening: true), SeatView.map);

    // Nobody knows yet, so it does not open the wrong one.
    expect(const SeatsState().viewFor(isListening: false), isNull);
  });
}
