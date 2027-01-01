import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:soldout/data/services/database/cached_events.dart';
import 'package:soldout/data/services/database/cached_tickets.dart';
import 'package:soldout/data/services/database/pending_items.dart';
import 'package:soldout/data/services/database/settings.dart';
import 'package:sqlite3/sqlite3.dart';

part 'app_database.g.dart';

/// What the phone keeps for when there is no internet. On the disk it is all
/// scrambled: without the key, nobody reads it.
@DriftDatabase(tables: [CachedEvents, CachedTickets, PendingItems, Settings])
class AppDatabase extends _$AppDatabase {
  new(super.e);

  /// Opens the [file] with the [key], 32 bytes in hexadecimal. One that the key
  /// does not open is of no use to anyone: it is replaced by an empty one.
  static Future<AppDatabase> open(File file, {required String key}) async {
    final path = file.path;
    await Isolate.run(() => _deleteUnlessOpenedBy(key, path));
    return AppDatabase(
      NativeDatabase.createInBackground(
        file,
        setup: (database) => _unlock(database, key),
      ),
    );
  }

  /// Whatever is being written gets to the end first: this waits for its turn,
  /// and has nothing to do in it.
  @override
  Future<void> close() async {
    await transaction(() async {});
    await super.close();
  }

  @override
  int get schemaVersion => 5;

  /// Step by step, for whoever skipped some updates. A table that is only made
  /// now is already the one of today, and has nothing to add.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (tables, from, _) async {
      if (from < 2) {
        await tables.createTable(pendingItems);
      } else {
        if (from < 3) await tables.addColumn(pendingItems, pendingItems.draft);
        if (from < 5) await tables.addColumn(pendingItems, pendingItems.place);
      }
      if (from < 4) await tables.createTable(cachedTickets);
    },
  );
}

void _deleteUnlessOpenedBy(String key, String path) {
  final database = sqlite3.open(path);
  try {
    _unlock(database, key);
    // A wrong key is only found out when something is read.
    database.select('SELECT count(*) FROM sqlite_master');
  } on SqliteException {
    database.close();
    for (final ending in const ['', '-journal', '-wal', '-shm']) {
      final part = File('$path$ending');
      if (part.existsSync()) part.deleteSync();
    }
  } finally {
    database.close();
  }
}

/// Without this check, a build that brought the wrong SQLite would write
/// everything in the open, and nobody would notice.
void _unlock(Database database, String key) {
  if (database.select('PRAGMA cipher').isEmpty) {
    throw StateError('This SQLite does not know how to encrypt');
  }
  database
    // As it is, with no derivation: these are already 32 random bytes.
    ..execute("PRAGMA key = 'raw:$key'")
    // What is erased goes away from the file, and not only from the tables.
    ..execute('PRAGMA secure_delete = ON');
}
