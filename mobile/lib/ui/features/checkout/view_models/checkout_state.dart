import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/coupon.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/payment_method.dart';
import 'package:soldout/domain/models/priced_hold.dart';
import 'package:soldout/domain/models/ticket_price.dart';
import 'package:soldout/domain/models/ticket_type.dart';

part 'checkout_state.freezed.dart';

/// A hold on its way to become an order: who pays what, and how.
@freezed
class const CheckoutState({
  /// This phone may know the seats before the server says what they cost.
  final Hold? hold,

  /// What the seats cost with no coupon, and what is left with it.
  final PricedHold? plain,
  final PricedHold? discounted,

  /// Why there is nothing to pay for.
  final Failure? failure,

  /// By the id of the seat. The ones that are not here are whole.
  final Map<String, TicketType> types = const {},
  final PaymentMethod method = .pix,

  /// What is in the field of the coupon. Null while nobody opened it.
  final String? typedCoupon,

  /// Why the coupon does not count.
  final Failure? couponRefusal,

  /// The login is open on top of the screen.
  final bool isSigningIn = false,

  /// An order left with these choices, and no answer came. It may be closed
  /// already, so they stay as they went.
  final bool isInDoubt = false,

  /// What the hold became. There is nothing left to do here.
  final Order? order,

  /// Why the last thing was not done, to be told once: whoever tells it gives
  /// it back with `refusalShown()`.
  final Failure? refusal,
}) with _$CheckoutState {
  bool get isWaiting => hold == null && failure == null;

  Coupon? get coupon => discounted?.coupon;

  /// A code is in the field, and the server did not say no to it yet.
  bool get hasCouponToCheck =>
      (typedCoupon?.trim().isNotEmpty ?? false) &&
      !(couponRefusal?.isRefusal ?? false);

  PricedHold? get _priced => discounted ?? plain;

  TicketType typeOf(String seatId) => types[seatId] ?? .full;

  /// Not every seat has a half price that this app knows of.
  bool hasHalfOf(String seatId) =>
      plain == null ||
      (plain?.prices[seatId]?.containsKey(TicketType.half) ?? false);

  /// Whether somebody has to bring a document.
  bool get hasHalf =>
      hold?.seats.any((seat) => typeOf(seat.id) == .half) ?? false;

  /// With the fee, and with the coupon when there is one.
  Money? totalOf(String seatId) => _priceIn(_priced, seatId)?.total;

  Money? get tickets => _sum(plain, (price) => price.price);
  Money? get fee => _sum(_priced, (price) => price.fee);
  Money? get total => _sum(_priced, (price) => price.total);

  /// What the coupon takes off.
  Money? get discount =>
      switch ((tickets, _sum(discounted, (price) => price.price))) {
        (final before?, final after?) => Money(before.cents - after.cents),
        _ => null,
      };

  /// What the order would be. Null before there are seats.
  OrderDraft? get draft => switch (hold) {
    Hold(:final id, :final seats, isOpen: true) => OrderDraft(
      holdId: id,
      types: {for (final seat in seats) seat.id: typeOf(seat.id)},
      method: method,
      coupon: coupon?.code,
    ),
    _ => null,
  };

  TicketPrice? _priceIn(PricedHold? priced, String seatId) =>
      priced?.prices[seatId]?[typeOf(seatId)];

  Money? _sum(PricedHold? priced, Money Function(TicketPrice price) part) =>
      priced == null
      ? null
      : Money.sumOf([
          for (final seat in priced.hold.seats)
            switch (_priceIn(priced, seat.id)) {
              final price? => part(price),
              null => null,
            },
        ]);
}
