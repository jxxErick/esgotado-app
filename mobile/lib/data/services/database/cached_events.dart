import 'package:drift/drift.dart';

/// The list that the app opened with the last time that there was internet.
class CachedEvents extends Table {
  TextColumn get id => text()();
  IntColumn get position => integer()();
  TextColumn get title => text()();
  DateTimeColumn get startsAt => dateTime()();
  TextColumn get venueName => text()();
  TextColumn get city => text()();
  BoolColumn get hasWaitingRoom => boolean()();
  IntColumn get priceFromInCents => integer().nullable()();

  /// The city that the person had chosen, or an empty text for all of them.
  TextColumn get listedFor => text()();
  DateTimeColumn get listedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
