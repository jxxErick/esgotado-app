import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/repositories/database_settings_repository.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/domain/models/seat_view.dart';

void main() {
  late AppDatabase database;
  late DatabaseSettingsRepository settings;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    settings = DatabaseSettingsRepository(database: database);
  });

  test('at first, no city was chosen', () async {
    expect(await settings.city(), isEmpty);
  });

  test('remembers the last one', () async {
    await settings.rememberCity('Recife');
    await settings.rememberCity('Olinda');

    expect(await settings.city(), 'Olinda');
  });

  test('forgets it when the person wants all of them', () async {
    await settings.rememberCity('Recife');
    await settings.rememberCity('');

    expect(await settings.city(), isEmpty);
  });

  test('the seats open in the map, until the person prefers a list', () async {
    expect(await settings.seatView(), SeatView.map);

    await settings.rememberSeatView(.list);
    expect(await settings.seatView(), SeatView.list);

    await settings.rememberSeatView(.map);
    expect(await settings.seatView(), SeatView.map);
  });

  test('each kind of notice has an answer, or none yet', () async {
    expect(await settings.wantsNotice(.turn), isNull);

    await settings.rememberNotice(.turn, isWanted: true);
    expect(await settings.wantsNotice(.turn), isTrue);
    expect(await settings.wantsNotice(.eventDay), isNull);

    await settings.rememberNotice(.turn, isWanted: false);
    expect(await settings.wantsNotice(.turn), isFalse);
  });

  test('the gate is where it was the last time', () async {
    expect(await settings.gatePost(), (eventId: '', gate: ''));

    await settings.rememberGatePost(eventId: 'event-1', gate: 'Portão A');
    await settings.rememberGatePost(eventId: 'event-1', gate: 'Portão B');

    expect(await settings.gatePost(), (eventId: 'event-1', gate: 'Portão B'));
  });

  test('a database that does not work forgets, and nothing else', () async {
    await database.customStatement('DROP TABLE settings');

    await settings.rememberCity('Recife');
    await settings.rememberGatePost(eventId: 'event-1', gate: 'Portão B');
    await settings.rememberSeatView(.list);
    await settings.rememberNotice(.turn, isWanted: true);

    expect(await settings.city(), isEmpty);
    expect(await settings.seatView(), SeatView.map);
    expect(await settings.wantsNotice(.turn), isNull);
    expect(await settings.gatePost(), (eventId: '', gate: ''));
  });
}
