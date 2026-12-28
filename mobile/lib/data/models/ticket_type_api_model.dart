import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/domain/models/ticket_type.dart';

/// The types of ticket, by the names that the API gives. Each one knows what
/// the app calls it: the seats of a hold and the ones of an order have it too.
@JsonEnum(valueField: 'code')
enum TicketTypeApiModel(final String code, final TicketType type) {
  full('FULL', .full),
  half('HALF', .half),

  /// One that the server learned after this app was built.
  unknown('?', .unknown);

  static TicketTypeApiModel of(TicketType type) =>
      values.singleWhere((it) => it.type == type);
}
