import 'package:drift/drift.dart';

/// What the person left halfway: the app may be closed in the meantime.
@DataClassName('PendingItemRow')
class PendingItems extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get eventId => text()();
  TextColumn get eventTitle => text()();
  IntColumn get seatCount => integer()();
  IntColumn get totalInCents => integer().nullable()();

  /// By the clock of the server.
  DateTimeColumn get expiresAt => dateTime()();

  /// What was chosen for a hold that is not an order yet, in JSON.
  TextColumn get draft => text().nullable()();

  /// How the line went when it was last heard of, in JSON.
  TextColumn get place => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
