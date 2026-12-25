import 'package:intl/intl.dart';
import 'package:soldout/domain/models/money.dart';

extension MoneyWords on Money {
  static final _reais = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$');

  /// "R$ 1.234,50", which never breaks between the symbol and the number.
  String get words => _reais.format(reais);
}
