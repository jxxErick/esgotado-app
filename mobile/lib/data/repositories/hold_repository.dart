import 'package:flutter/foundation.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/priced_hold.dart';
import 'package:soldout/domain/models/result.dart';

/// The seats that the server keeps for the person until the payment.
abstract interface class HoldRepository {
  /// The open ones that this phone knows of, by event: there is one in each, at
  /// most.
  ValueListenable<Map<String, Hold>> get open;

  /// The seats of a request that nobody knows how it ended, or that is still on
  /// its way. They may already be of the person.
  Set<String> awaitedIn(String eventId);

  /// All of the seats, or none. Asking again for the same ones, when no answer
  /// came, never makes a second hold. An event with a line wants the [pass] of
  /// it.
  Future<Result<Hold>> hold(
    String eventId,
    List<String> seatIds, {
    QueuePass? pass,
  });

  /// One that this phone did not know of: it was made on the site, or before
  /// the app was closed.
  Future<Result<Hold>> find(String holdId);

  /// What each seat costs. A [coupon] counts in the prices, and none of its
  /// uses is taken.
  Future<Result<PricedHold>> price(String holdId, {String? coupon});

  /// The hold as it is now. When the server does not say, as the clock tells.
  Future<Hold> refresh(Hold hold);

  /// Lets the seats go, and says how the hold ended: it may already have been
  /// over, paid on the site for one.
  Future<Result<HoldStatus>> release(Hold hold);

  /// Nothing of the person stays on this phone.
  void forget();
}
