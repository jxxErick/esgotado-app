import 'package:json_annotation/json_annotation.dart';

/// The kinds of event, by the names that the API gives them.
@JsonEnum(valueField: 'code')
enum EventCategoryApiModel(final String code) {
  show('SHOW'),
  festival('FESTIVAL'),
  theater('THEATER'),
  comedy('COMEDY'),
  sports('SPORTS'),
  other('OTHER'),

  /// One that the server learned after this app was built.
  unknown('?'),
}
