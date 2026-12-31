import 'package:drift/drift.dart';

/// The tickets of whoever is in. At the door there may be no internet to ask
/// for them.
class CachedTickets extends Table {
  TextColumn get id => text()();

  /// In the order that the server gave them.
  IntColumn get position => integer()();
  TextColumn get eventId => text()();
  TextColumn get eventTitle => text()();
  TextColumn get venueName => text()();
  TextColumn get city => text()();
  DateTimeColumn get startsAt => dateTime()();
  TextColumn get sector => text()();
  TextColumn get row => text()();
  IntColumn get number => integer()();
  TextColumn get type => text()();
  TextColumn get status => text()();
  DateTimeColumn get usedAt => dateTime().nullable()();

  /// What the QR says: the reason why this database is encrypted.
  TextColumn get code => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
