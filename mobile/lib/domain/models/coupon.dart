import 'package:freezed_annotation/freezed_annotation.dart';

part 'coupon.freezed.dart';

/// A discount that the server gave.
@freezed
class const Coupon({required final String code, required final int percentOff})
    with _$Coupon;
