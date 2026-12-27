import 'package:soldout/data/models/hold_api_model.dart';
import 'package:soldout/data/models/seat_map_api_model.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/domain/models/result.dart';

/// The seats, and all that is done with them.
class const BookingApiService({
  required final ApiHttpClient _http,

  /// The one that says who is asking.
  required final ApiHttpClient _signed,
}) {
  static const _holds = '/api/booking/holds';

  /// Every seat of the event, as it is at this moment. Open to anyone.
  Future<Result<SeatMapApiModel>> seatMap(String eventId) => _http.get(
    '/api/booking/events/$eventId/seats',
    read: SeatMapApiModel.fromJson,
  );

  /// All of the seats, or none. The same [key] always gives the same hold,
  /// whatever became of it.
  Future<Result<HoldApiModel>> hold(
    String eventId,
    List<String> seatIds, {
    required String key,
  }) => _signed.post(
    _holds,
    headers: {'Idempotency-Key': key},
    body: {'eventId': eventId, 'seatIds': seatIds},
    read: HoldApiModel.fromJson,
  );

  Future<Result<HoldApiModel>> findHold(String holdId) =>
      _signed.get('$_holds/$holdId', read: HoldApiModel.fromJson);

  /// Refused when there is nothing left to release.
  Future<Result<void>> release(String holdId) =>
      _signed.delete('$_holds/$holdId');
}
