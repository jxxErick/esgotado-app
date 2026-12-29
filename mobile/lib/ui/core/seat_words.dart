import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/ui/core/date_words.dart';

extension SeatWords on List<NamedSeat> {
  /// "C7 e C8" to who is looking at the [sector] of all of them. To anybody
  /// else, "Camarote A1, Cadeira Inferior C7 e C8".
  String wordsIn(String? sector) {
    final names = <String, List<String>>{};
    for (final NamedSeat(sector: name, :row, :number) in this) {
      (names[name] ??= []).add('$row$number');
    }
    return [
      for (final MapEntry(key: name, value: seats) in names.entries)
        if (names.length == 1 && name == sector)
          _listed(seats)
        else
          '$name ${_listed(seats)}',
    ].join(', ');
  }

  /// "C7 e C8 voltaram à venda."
  String backOnSaleWordsIn(String? sector) =>
      '${wordsIn(sector)} ${length == 1 ? 'voltou' : 'voltaram'} à venda.';

  /// "C7, C8 e C9"
  static String _listed(List<String> names) => switch (names) {
    [...final others, final last] when others.isNotEmpty =>
      '${others.join(', ')} e $last',
    _ => names.join(),
  };
}

extension HoldWords on Hold {
  /// An hour, and not how long is left: the person may leave and come back.
  String get deadlineWords {
    final kept = seats.length == 1 ? 'Guardado' : 'Guardados';
    return '$kept para você até as ${expiresAt.hourWords}';
  }
}
