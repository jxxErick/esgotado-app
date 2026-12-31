import 'package:intl/intl.dart';
import 'package:soldout/domain/models/line_spot.dart';

extension PlaceWords on PlaceInLine {
  static final _number = NumberFormat.decimalPattern('pt_BR');

  /// "4.812º"
  String get ordinal => '${_number.format(position)}º';

  /// For who listens to it: the sign of the [ordinal] sounds like a degree.
  String get spokenPosition =>
      'Você é o número ${_number.format(position)} da fila';

  /// "4.811 pessoas na sua frente"
  String get aheadWords => switch (ahead) {
    0 => 'Ninguém na sua frente',
    1 => '1 pessoa na sua frente',
    final ahead => '${_number.format(ahead)} pessoas na sua frente',
  };

  /// "andou 188"
  String get movedWords => 'andou ${_number.format(moved)}';
}
