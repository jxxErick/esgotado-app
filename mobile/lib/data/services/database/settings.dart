import 'package:drift/drift.dart';

/// What the app remembers from one visit to the next, a line for each thing.
class Settings extends Table {
  TextColumn get name => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {name};
}
