import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/ticket_type.dart';

extension BoughtSeatsWords on List<OrderedSeat> {
  /// "C7 inteira e C8 meia", with the names of the sectors only when there is
  /// more than one: "Camarote A1 inteira, Cadeira Inferior C7 meia".
  String get words {
    final sectors = <String, List<String>>{};
    for (final OrderedSeat(:seat, :type) in this) {
      (sectors[seat.sector] ??= []).add(
        '${seat.row}${seat.number}${type.afterSeat}',
      );
    }
    return switch (sectors.values.toList()) {
      [final seats] => _listed(seats),
      _ => [
        for (final MapEntry(key: name, value: seats) in sectors.entries)
          '$name ${_listed(seats)}',
      ].join(', '),
    };
  }

  /// "C7, C8 e C9"
  static String _listed(List<String> names) => switch (names) {
    [...final others, final last] when others.isNotEmpty =>
      '${others.join(', ')} e $last',
    _ => names.join(),
  };
}

extension on TicketType {
  String get afterSeat => switch (this) {
    .full => ' inteira',
    .half => ' meia',
    .unknown => '',
  };
}

extension TroubleWords on Failure {
  /// The screen goes on asking by itself, so there is nothing to do about it.
  String get waitingWords => switch (this) {
    OfflineFailure() =>
      'Sem internet. Quando ela voltar, esta tela confirma sozinha.',
    _ => 'O servidor não respondeu. Esta tela continua perguntando.',
  };
}
