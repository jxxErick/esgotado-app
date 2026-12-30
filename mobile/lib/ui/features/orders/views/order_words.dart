import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';

extension BoughtSeatsWords on List<OrderedSeat> {
  /// "C7 inteira e C8 meia", with the names of the sectors only when there is
  /// more than one: "Camarote A1 inteira, Cadeira Inferior C7 meia".
  String get words {
    final sectors = <String, List<String>>{};
    for (final bought in this) {
      (sectors[bought.seat.sector] ??= []).add(bought._name);
    }
    return switch (sectors.values.toList()) {
      [final seats] => _listed(seats),
      _ => [
        for (final MapEntry(key: name, value: seats) in sectors.entries)
          '$name ${_listed(seats)}',
      ].join(', '),
    };
  }

  /// What is printed on the stub: "C7 inteira, C8 meia" for the "Cadeira
  /// Inferior, fileira C". Without the row, "2 inteira, 3 meia" would be how
  /// many there are.
  Map<String, String> get byRow {
    final rows = <String, List<String>>{};
    for (final bought in this) {
      final seat = bought.seat;
      (rows['${seat.sector}, fileira ${seat.row}'] ??= []).add(bought._name);
    }
    return rows.map((row, seats) => MapEntry(row, seats.join(', ')));
  }

  /// "C7, C8 e C9"
  static String _listed(List<String> names) => switch (names) {
    [...final others, final last] when others.isNotEmpty =>
      '${others.join(', ')} e $last',
    _ => names.join(),
  };
}

extension on OrderedSeat {
  /// "C7 inteira"
  String get _name {
    final name = '${seat.row}${seat.number}';
    return switch (type) {
      .full => '$name inteira',
      .half => '$name meia',
      .unknown => name,
    };
  }
}

extension TroubleWords on Failure {
  /// The screen goes on asking by itself, so there is nothing to do about it.
  String get waitingWords => switch (this) {
    OfflineFailure() =>
      'Sem internet. Quando ela voltar, esta tela confirma sozinha.',
    _ => 'O servidor não respondeu. Esta tela continua perguntando.',
  };
}
