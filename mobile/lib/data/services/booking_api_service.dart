import 'package:soldout/data/models/seat_map_api_model.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/domain/models/result.dart';

/// The seats, and all that is done with them.
class const BookingApiService({required final ApiHttpClient _http}) {
  /// Every seat of the event, as it is at this moment. Open to anyone.
  Future<Result<SeatMapApiModel>> seatMap(String eventId) => _http.get(
    '/api/booking/events/$eventId/seats',
    read: SeatMapApiModel.fromJson,
  );
}
