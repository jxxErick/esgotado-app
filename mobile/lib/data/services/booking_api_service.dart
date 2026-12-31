import 'package:soldout/data/models/hold_api_model.dart';
import 'package:soldout/data/models/order_api_model.dart';
import 'package:soldout/data/models/payment_method_api_model.dart';
import 'package:soldout/data/models/seat_map_api_model.dart';
import 'package:soldout/data/models/ticket_api_model.dart';
import 'package:soldout/data/models/ticket_type_api_model.dart';
import 'package:soldout/data/models/waiting_room_api_model.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/domain/models/result.dart';

/// The seats, and all that is done with them.
class const BookingApiService({
  required final ApiHttpClient _http,

  /// The one that says who is asking.
  required final ApiHttpClient _signed,
}) {
  static const _holds = '/api/booking/holds';
  static const _orders = '/api/booking/orders';
  static const _waitingRoom = '/api/booking/waiting-room';

  /// Every seat of the event, as it is at this moment. Open to anyone.
  Future<Result<SeatMapApiModel>> seatMap(String eventId) => _http.get(
    '/api/booking/events/$eventId/seats',
    read: SeatMapApiModel.fromJson,
  );

  /// Takes a place in the line of the event, once: whoever asks again keeps the
  /// one they have.
  Future<Result<WaitingRoomApiModel>> joinLine(String eventId) => _signed.post(
    '$_waitingRoom/$eventId/join',
    read: WaitingRoomApiModel.fromJson,
  );

  Future<Result<WaitingRoomApiModel>> findInLine(String eventId) =>
      _signed.get('$_waitingRoom/$eventId', read: WaitingRoomApiModel.fromJson);

  /// All of the seats, or none. The same [key] always gives the same hold,
  /// whatever became of it. An event with a line wants its [pass].
  Future<Result<HoldApiModel>> hold(
    String eventId,
    List<String> seatIds, {
    required String key,
    String? pass,
  }) => _signed.post(
    _holds,
    headers: {'Idempotency-Key': key, 'X-Queue-Pass': ?pass},
    body: {'eventId': eventId, 'seatIds': seatIds},
    read: HoldApiModel.fromJson,
  );

  /// With a [coupon] the prices come with the discount, and none of its uses is
  /// taken.
  Future<Result<HoldApiModel>> findHold(String holdId, {String? coupon}) =>
      _signed.get(
        '$_holds/$holdId',
        query: {'coupon': ?coupon},
        read: HoldApiModel.fromJson,
      );

  /// Refused when there is nothing left to release.
  Future<Result<void>> release(String holdId) =>
      _signed.delete('$_holds/$holdId');

  /// Every seat of the hold has its type in [tickets]. The first order is the
  /// only one that a hold has: whoever asks again gets it back, whatever they
  /// ask for.
  Future<Result<OrderApiModel>> placeOrder(
    String holdId, {
    required Map<String, TicketTypeApiModel> tickets,
    required PaymentMethodApiModel method,
    String? coupon,
  }) => _signed.post(
    _orders,
    body: {
      'holdId': holdId,
      'tickets': [
        for (final MapEntry(key: seatId, value: type) in tickets.entries)
          {'seatId': seatId, 'type': type.code},
      ],
      'paymentMethod': method.code,
      'couponCode': ?coupon,
    },
    read: OrderApiModel.fromJson,
  );

  /// All that the person ever bought, the newest first.
  Future<Result<List<OrderApiModel>>> orders() =>
      _signed.getAll(_orders, read: OrderApiModel.fromJson);

  Future<Result<OrderApiModel>> findOrder(String orderId) =>
      _signed.get('$_orders/$orderId', read: OrderApiModel.fromJson);

  /// Every ticket that the person ever had, the newest purchase first.
  Future<Result<List<TicketApiModel>>> tickets() =>
      _signed.getAll('/api/booking/tickets', read: TicketApiModel.fromJson);
}
