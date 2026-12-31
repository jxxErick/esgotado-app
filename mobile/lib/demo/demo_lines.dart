import 'dart:io';

import 'package:clock/clock.dart';
import 'package:soldout/demo/demo_answer.dart';
import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_turn.dart';

/// The virtual lines of the demo, by the rules of the API: whoever comes in
/// takes the end, and a pass is good for fifteen minutes.
class DemoLines {
  static const _pace = Duration(minutes: 1);

  /// Soon enough for whoever has just come in to see the line move.
  static const _untilFirstBatch = Duration(seconds: 20);

  /// Nobody has a quarter of an hour to see how it ends.
  static const _hurry = Duration(seconds: 30);

  final _turns = <String, DemoTurn>{};

  /// Whoever is there already keeps their place, or their pass.
  DemoAnswer join(DemoEvent event) =>
      _refusalOf(event) ??
      _say(
        event,
        _turnIn(event) ??
            (_turns[event.id] = DemoTurn(
              at: clock.now().toUtc().add(
                _untilFirstBatch + _pace * (DemoTurn.batches - 1),
              ),
              pace: _pace,
            )),
      );

  DemoAnswer find(DemoEvent event) =>
      _refusalOf(event) ??
      switch (_turnIn(event)) {
        final turn? => _say(event, turn),
        null => DemoAnswer.notFound('Você não está na fila deste evento.'),
      };

  /// Why the seats of the [event] are not for whoever brings this [pass]. Null
  /// when they are.
  DemoAnswer? stop(DemoEvent event, {required String? pass}) {
    if (!event.waitingRoomEnabled) return null;
    final turn = _turns[event.id];
    return switch (turn) {
      _ when pass == null => _noPass(
        'Este evento tem fila virtual: entre na sala de espera e, quando '
        'chegar sua vez, escolha os assentos.',
      ),
      _ when turn == null || !turn.hasCome || turn.pass != pass => _noPass(
        'Esse passe da fila não vale aqui. Entre na sala de espera deste '
        'evento.',
      ),
      _ when turn.isLost => _noPass(
        'Seu passe da fila venceu. Entre na sala de espera de novo.',
      ),
      _ => null,
    };
  }

  /// The rest of every line goes in at once, or almost.
  void hurry() =>
      _turns.updateAll((_, turn) => turn.hasCome ? turn : turn.within(_hurry));

  Map<String, Object?> toMemory() =>
      _turns.map((eventId, turn) => MapEntry(eventId, turn.toMemory()));

  /// The lines went on while the app was closed.
  void recall(Map<String, Object?> memory) {
    for (final MapEntry(key: eventId, value: turn) in memory.entries) {
      if (DemoTurn.fromMemory(turn) case final turn?) _turns[eventId] = turn;
    }
  }

  DemoTurn? _turnIn(DemoEvent event) => switch (_turns[event.id]) {
    final turn? when !turn.isLost => turn,
    _ => null,
  };

  static DemoAnswer? _refusalOf(DemoEvent event) {
    if (event.waitingRoomEnabled) return null;
    return DemoAnswer.broken(
      'Este evento não tem fila: é só escolher os assentos no mapa.',
    );
  }

  static DemoAnswer _say(DemoEvent event, DemoTurn turn) =>
      DemoAnswer.json({'eventId': event.id, ...turn.toJson()});

  static DemoAnswer _noPass(String detail) => DemoAnswer.problem(
    HttpStatus.forbidden,
    type: 'queue-pass',
    title: 'Fila virtual',
    detail: detail,
  );
}
