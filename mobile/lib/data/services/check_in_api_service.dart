import 'package:soldout/data/models/check_in_api_model.dart';
import 'package:soldout/data/models/check_in_event_api_model.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/domain/models/result.dart';

/// The gate, for whoever works there.
class const CheckInApiService({
  required final ApiHttpClient _signed,

  /// The same, but it never asks twice. The first time may have let the ticket
  /// in, and the second would hear that it was used.
  required final ApiHttpClient _once,
}) {
  static const _checkIns = '/api/booking/check-ins';

  /// The one that started a few hours ago and the next ones, the soonest first.
  Future<Result<List<CheckInEventApiModel>>> events() =>
      _signed.getAll('$_checkIns/events', read: CheckInEventApiModel.fromJson);

  /// The [code] is what the QR says, whatever it is. The [gate] stays on the
  /// ticket, for whoever reads it again.
  Future<Result<CheckInApiModel>> checkIn(
    String code, {
    required String eventId,
    required String gate,
  }) => _once.post(
    _checkIns,
    body: {'eventId': eventId, 'gate': gate, 'code': code},
    read: CheckInApiModel.fromJson,
  );
}
