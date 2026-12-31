import 'package:flutter/foundation.dart';
import 'package:soldout/data/repositories/waiting_room_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/result.dart';

/// A line that is where the test says.
class FakeWaitingRoomRepository({List<LineSpot> known = const []})
    implements WaitingRoomRepository {
  @override
  final ValueNotifier<Map<String, LineSpot>> spots = ValueNotifier({
    for (final spot in known) spot.eventId: spot,
  });

  /// What the next questions get, one each. The last one stays.
  List<Result<LineSpot>> answers = [const Failed(OfflineFailure())];

  /// While there is one, the answers wait for it.
  Future<void>? delay;

  final joined = <String>[];
  final asked = <String>[];

  int get questions => joined.length + asked.length;

  @override
  Future<Result<LineSpot>> join(String eventId) {
    joined.add(eventId);
    return _answer(eventId);
  }

  @override
  Future<Result<LineSpot>> find(String eventId) {
    asked.add(eventId);
    return _answer(eventId);
  }

  @override
  void forget() => spots.value = const {};

  Future<Result<LineSpot>> _answer(String eventId) async {
    final answer = answers.length > 1 ? answers.removeAt(0) : answers.single;
    await delay;
    switch (answer) {
      case Ok(value: final spot):
        spots.value = {...spots.value, eventId: spot};
      case Failed(:final failure) when failure.isRefusal:
        spots.value = {...spots.value}..remove(eventId);
      case Failed():
        break;
    }
    return answer;
  }
}

/// What the server says to whoever is not in the line.
const notInLine = ServerFailure(
  status: 404,
  type: 'urn:soldout:problem:not-found',
  title: 'Não encontrado',
  detail: 'Você não está na fila deste evento.',
);

const salesOver = ServerFailure(
  status: 422,
  type: 'urn:soldout:problem:business-rule',
  title: 'Não foi possível concluir',
  detail: 'As vendas deste evento já terminaram.',
);
