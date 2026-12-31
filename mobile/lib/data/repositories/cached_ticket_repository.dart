import 'dart:async';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/models/ticket_api_model.dart';
import 'package:soldout/data/models/ticket_status_api_model.dart';
import 'package:soldout/data/repositories/ticket_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/ticket.dart';
import 'package:soldout/domain/models/ticket_type.dart';
import 'package:soldout/domain/models/wallet.dart';

/// Keeps every ticket in a line of the database, and reads them from there.
class CachedTicketRepository({
  required final BookingApiService _booking,
  required final AppDatabase _database,
  required final ServerClock _clock,
}) implements TicketRepository {
  static final _log = Logger('CachedTicketRepository');

  /// The setting with the hour of the last answer: having no ticket is an
  /// answer too.
  static const _updatedAt = 'ticketsUpdatedAt';

  var _lastQuestion = 0;

  /// The answers up to this one are of no use. There is a newer one, or whoever
  /// asked is not here anymore.
  var _lastAnswer = 0;

  @override
  Stream<Wallet> watch() {
    final (tickets, settings) = (_database.cachedTickets, _database.settings);
    final everything =
        (_database.select(settings)
              ..where((setting) => setting.name.equals(_updatedAt)))
            .join([leftOuterJoin(tickets, const Constant(true))])
          ..orderBy([
            OrderingTerm.asc(tickets.startsAt),
            OrderingTerm.asc(tickets.position),
          ]);
    return everything
        .watch()
        .map(
          (rows) => _walletIn([
            for (final row in rows) ?row.readTableOrNull(tickets),
          ], updatedAt: rows.firstOrNull?.readTable(settings).value),
        )
        .transform(
          StreamTransformer.fromHandlers(
            handleError: (error, _, wallets) {
              _log.severe('The tickets were not read: ${error.runtimeType}');
              wallets.add(const Wallet());
            },
          ),
        );
  }

  @override
  Future<Result<void>> refresh() async {
    final question = ++_lastQuestion;
    switch (await _booking.tickets()) {
      case Ok() when question <= _lastAnswer:
        return const Ok(null);
      case Ok(:final value):
        _lastAnswer = question;
        return await _keep(value, updatedAt: _clock.now());
      case Failed(:final failure):
        return Failed(failure);
    }
  }

  @override
  Future<void> forget() async {
    _lastAnswer = _lastQuestion;
    try {
      await _database.transaction(() async {
        await _database.delete(_database.cachedTickets).go();
        await (_database.delete(
          _database.settings,
        )..where((setting) => setting.name.equals(_updatedAt))).go();
      });
    } on Exception catch (error) {
      _log.severe('The tickets were not erased: ${error.runtimeType}');
    }
  }

  /// All of the new ones, or all of the old ones: never some of each.
  Future<Result<void>> _keep(
    List<TicketApiModel> tickets, {
    required DateTime updatedAt,
  }) async {
    final table = _database.cachedTickets;
    try {
      await _database.transaction(() async {
        await _database.delete(table).go();
        await _database.batch(
          (batch) => batch.insertAll(table, [
            for (final (position, ticket) in tickets.indexed)
              _rowOf(ticket, position: position),
          ]),
        );
        await _database
            .into(_database.settings)
            .insertOnConflictUpdate(
              SettingsCompanion.insert(
                name: _updatedAt,
                value: updatedAt.toIso8601String(),
              ),
            );
      });
      return const Ok(null);
    } on Exception catch (error) {
      _log.severe('The tickets were not kept: ${error.runtimeType}');
      return const Failed(NotKeptFailure());
    }
  }

  static CachedTicketsCompanion _rowOf(
    TicketApiModel ticket, {
    required int position,
  }) => CachedTicketsCompanion.insert(
    id: ticket.ticketId,
    position: position,
    eventId: ticket.eventId,
    eventTitle: ticket.eventTitle,
    venueName: ticket.venueName,
    city: ticket.city,
    startsAt: ticket.startsAt.toUtc(),
    sector: ticket.sectorName,
    row: ticket.row,
    number: ticket.number,
    type: ticket.ticketType.type.name,
    status: _statusOf(ticket.status).name,
    usedAt: Value(ticket.checkedInAt?.toUtc()),
    code: ticket.code,
  );

  static Wallet _walletIn(
    List<CachedTicket> rows, {
    required String? updatedAt,
  }) => Wallet(
    events: [
      for (final MapEntry(key: eventId, value: tickets)
          in rows.groupListsBy((row) => row.eventId).entries)
        EventTickets(
          eventId: eventId,
          title: tickets.first.eventTitle,
          venueName: tickets.first.venueName,
          city: tickets.first.city,
          startsAt: tickets.first.startsAt,
          tickets: [for (final row in tickets) _ticketFrom(row)],
        ),
    ],
    updatedAt: updatedAt == null ? null : DateTime.parse(updatedAt),
  );

  static Ticket _ticketFrom(CachedTicket row) => Ticket(
    id: row.id,
    sector: row.sector,
    row: row.row,
    number: row.number,
    type: TicketType.values.asNameMap()[row.type] ?? .unknown,
    status: TicketStatus.values.asNameMap()[row.status] ?? .unknown,
    code: row.code,
    usedAt: row.usedAt,
  );

  static TicketStatus _statusOf(TicketStatusApiModel status) =>
      switch (status) {
        .valid => .valid,
        .used => .used,
        .unknown => .unknown,
      };
}
