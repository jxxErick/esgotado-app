import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../../fakes/some_tickets.dart';

void main() {
  final key = 'c7' * 32;

  group('on the disk', () {
    late File file;

    setUp(() async {
      final folder = await Directory.systemTemp.createTemp('soldout');
      file = File('${folder.path}/soldout.db');
      addTearDown(() => folder.delete(recursive: true));
    });

    Future<void> write(String city, {required String key}) async {
      final database = await AppDatabase.open(file, key: key);
      await database
          .into(database.settings)
          .insert(SettingsCompanion.insert(name: 'city', value: city));
      await database.close();
    }

    Future<List<String>> read({required String key}) async {
      final database = await AppDatabase.open(file, key: key);
      final settings = await database.select(database.settings).get();
      await database.close();
      return [for (final setting in settings) setting.value];
    }

    test('it remembers', () async {
      await write('João Pessoa', key: key);

      expect(await read(key: key), ['João Pessoa']);
    });

    test('nobody reads the file without the key', () async {
      await write('João Pessoa', key: key);

      final bytes = latin1.decode(file.readAsBytesSync());
      expect(bytes, isNot(contains('Pessoa')));
      expect(bytes, isNot(contains('settings')));
      expect(bytes, isNot(contains('SQLite format 3')));

      final thief = sqlite3.open(file.path);
      addTearDown(thief.close);
      expect(
        () => thief.select('SELECT * FROM settings'),
        throwsA(isA<SqliteException>()),
      );
    });

    group('a ticket', () {
      Future<void> keep() async {
        final database = await AppDatabase.open(file, key: key);
        await database
            .into(database.cachedTickets)
            .insert(
              CachedTicketsCompanion.insert(
                id: 'ticket-1',
                position: 0,
                eventId: 'event-1',
                eventTitle: 'Noite do Rock',
                venueName: 'Arena Recife',
                city: 'Recife',
                startsAt: DateTime.utc(2027, 1, 17),
                sector: 'Cadeira Inferior',
                row: 'C',
                number: 7,
                type: 'full',
                status: 'valid',
                code: codeOf('C7'),
              ),
            );
        await database.close();
      }

      /// All that there is in the file, even in the pages that no table uses.
      String withNoSecrets() {
        sqlite3.open(file.path)
          ..execute("PRAGMA key = 'raw:$key'")
          ..execute("PRAGMA rekey = ''")
          ..close();
        return latin1.decode(file.readAsBytesSync());
      }

      test('is not in the file for whoever has no key', () async {
        await keep();

        final bytes = latin1.decode(file.readAsBytesSync());
        expect(bytes, isNot(contains(codeOf('C7'))));
        expect(withNoSecrets(), contains(codeOf('C7')));
      });

      test('that was erased is nowhere, not even with the key', () async {
        await keep();
        final database = await AppDatabase.open(file, key: key);
        await database.delete(database.cachedTickets).go();
        await database.close();

        expect(withNoSecrets(), isNot(contains(codeOf('C7'))));
      });
    });

    test('what is being written gets to the end before it closes', () async {
      final database = await AppDatabase.open(file, key: key);
      final writing = database.transaction(
        () => database
            .into(database.settings)
            .insert(SettingsCompanion.insert(name: 'city', value: 'Recife')),
      );

      await database.close();

      await writing;
      expect(await read(key: key), ['Recife']);
    });

    test('with another key, it starts empty', () async {
      await write('João Pessoa', key: key);

      expect(await read(key: 'c8' * 32), isEmpty);
      expect(await read(key: 'c8' * 32), isEmpty);
    });

    test('a file that is not a database is replaced', () async {
      await file.writeAsString('Ingressos: C7, C8. ' * 400);

      expect(await read(key: key), isEmpty);
      await write('Recife', key: key);
      expect(await read(key: key), ['Recife']);
    });
  });

  group('the tables', () {
    /// A phone with nothing, or with what an older version left on it.
    Future<Database> phoneWith({String? tables, int version = 0}) async {
      final opened = sqlite3.openInMemory();
      if (tables != null) {
        opened
          ..execute(tables)
          ..userVersion = version;
      }
      final database = AppDatabase(NativeDatabase.opened(opened));
      addTearDown(database.close);
      await database.customSelect('SELECT 1').get();
      return opened;
    }

    test('are the ones on file for this version', () async {
      final phone = await phoneWith();
      final now = '${_statementsOf(phone).join(';\n\n')};\n';
      final file = File('$_schemas/v${phone.userVersion}.sql');

      if (autoUpdateGoldenFiles) await file.writeAsString(now);

      expect(
        now,
        file.readAsStringSync().replaceAll('\r\n', '\n'),
        reason:
            'The phones out there have the tables that are on file. To change '
            'them, raise schemaVersion, write the migration, and draw the new '
            'file with flutter test --update-goldens. The old ones stay.',
      );
    });

    test('are left alone or emptied when the person leaves', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);

      const leftAlone = {'cached_events', 'settings'};
      const emptied = {'cached_tickets', 'pending_items'};
      expect(
        {for (final table in database.allTables) table.actualTableName},
        {...leftAlone, ...emptied},
        reason:
            'A new table has to be in one of the two lists. One that keeps '
            'something of the person has to be emptied by SignOutUseCase.',
      );
    });

    // Whoever skipped some updates goes through all of them at once.
    for (final past in Directory(_schemas).listSync().whereType<File>()) {
      final name = past.uri.pathSegments.last;
      test('of $name become the ones of today', () async {
        final old = await phoneWith(
          tables: past.readAsStringSync(),
          version: int.parse(name.replaceAll(RegExp(r'\D'), '')),
        );

        expect(_columnsOf(old), _columnsOf(await phoneWith()));
      });
    }
  });
}

const _schemas = 'test/data/services/database/schemas';

List<String> _statementsOf(Database database) => [
  for (final row in database.select('''
    SELECT sql FROM sqlite_master
    WHERE name NOT LIKE 'sqlite_%' ORDER BY name
  '''))
    '${row['sql']}',
];

/// What the tables have, however the words that made them were written.
List<String> _columnsOf(Database database) => [
  for (final row in database.select('''
    SELECT m.name || '.' || c.name, c.type, c."notnull", c.dflt_value, c.pk
    FROM sqlite_master m JOIN pragma_table_info(m.name) c
    ORDER BY m.name, c.name
  '''))
    row.values.join(' '),
];
