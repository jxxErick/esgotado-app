import 'package:clock/clock.dart';
import 'package:soldout/demo/demo_answer.dart';
import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_events.dart';
import 'package:soldout/demo/demo_sample.dart';
import 'package:soldout/demo/demo_seats.dart';
import 'package:soldout/demo/demo_ticket.dart';

/// When a ticket went in, and by which gate.
typedef DemoEntry = ({DateTime at, String gate});

/// The gate of the demo, by the rules of the API: a ticket lets somebody in
/// only once, and only to its event.
class DemoGate({
  /// The tickets of whoever is trying the demo.
  required final Iterable<DemoTicket> Function() _issued,
  required final DemoSeats Function(DemoEvent event) _seatsOf,
}) {
  /// By the seats of the tickets.
  final _entries = <String, DemoEntry>{};

  /// Null while nobody went in with it.
  DemoEntry? entryOf(DemoTicket ticket) => _entries[ticket.seat.id];

  DemoAnswer checkIn(
    String code, {
    required DemoEvent event,
    required String gate,
  }) {
    final sample = DemoSample.withCode(code);
    final ticket = sample == null
        ? _issued().where((ticket) => ticket.code == code).firstOrNull
        : _ticketOf(sample, event);
    if (ticket == null) {
      return _invalid(
        'Este QR não é um ingresso do Esgotado: pode ser falso ou ter sido '
        'alterado.',
      );
    }
    if (ticket.event.id != event.id) {
      return _invalid('Este ingresso é de outro evento.', ticket: ticket);
    }
    final before = entryOf(ticket);
    final entry = before ?? (at: clock.now().toUtc(), gate: gate);
    _entries[ticket.seat.id] = entry;
    return DemoAnswer.json({
      'result': before == null ? 'VALID' : 'ALREADY_USED',
      'reason': null,
      ...ticket.toJson(clock.now()),
      'checkedInAt': entry.at.toIso8601String(),
      'checkedInGate': entry.gate,
    }, isLost: sample == .unheard && before == null);
  }

  Map<String, Object?> toMemory() => {
    for (final MapEntry(key: seat, value: (:at, :gate)) in _entries.entries)
      seat: {'at': at.toIso8601String(), 'gate': gate},
  };

  /// Whoever went in before the app closed is still in.
  void recall(Map<String, Object?> memory) {
    for (final MapEntry(key: seat, value: entry) in memory.entries) {
      if (entry case {'at': final String at, 'gate': final String gate}) {
        if (DateTime.tryParse(at) case final at?) {
          _entries[seat] = (at: at, gate: gate);
        }
      }
    }
  }

  /// The ones that the person bought come first: the wallet then shows that
  /// they were used.
  DemoTicket? _ticketOf(DemoSample sample, DemoEvent event) {
    DemoTicket bought(String type, {required DemoTicket or}) =>
        _issued()
            .where((it) => it.event.id == event.id && it.type == type)
            .firstOrNull ??
        or;
    return switch (sample) {
      .whole => bought('FULL', or: _ofSomebody(0, event)),
      .half => bought('HALF', or: _ofSomebody(1, event, type: 'HALF')),
      .unheard => _ofSomebody(2, event),
      .ofAnotherEvent => _ofSomebody(
        0,
        demoEvents.firstWhere((other) => other.id != event.id),
      ),
      .fake => null,
    };
  }

  /// The person who bought it is not in the demo.
  DemoTicket _ofSomebody(int index, DemoEvent event, {String type = 'FULL'}) {
    final seat = _seatsOf(event).ofOthers[index];
    return DemoTicket(id: seat.id, event: event, seat: seat, type: type);
  }

  static DemoAnswer _invalid(String reason, {DemoTicket? ticket}) =>
      DemoAnswer.json({
        'result': 'INVALID',
        'reason': reason,
        'ticketId': ticket?.id,
        'eventId': ticket?.event.id,
        'eventTitle': ticket?.event.title,
        'startsAt': ticket?.event.startsAt(clock.now()).toIso8601String(),
        'sectorName': null,
        'row': null,
        'number': null,
        'ticketType': null,
        'checkedInAt': null,
        'checkedInGate': null,
      });
}
