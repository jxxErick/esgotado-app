import 'package:soldout/data/models/payment_api_model.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/domain/models/result.dart';

/// How the money of an order goes.
class const PaymentApiService({required final ApiHttpClient _signed}) {
  /// Not found for a moment after the order is placed: the payment service
  /// hears of it by a message.
  Future<Result<PaymentApiModel>> paymentOf(String orderId) => _signed.get(
    '/api/payments/orders/$orderId',
    read: PaymentApiModel.fromJson,
  );
}
