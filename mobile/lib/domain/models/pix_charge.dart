import 'package:freezed_annotation/freezed_annotation.dart';

part 'pix_charge.freezed.dart';

/// What the bank needs to be told, for the Pix to be paid.
@freezed
class const PixCharge({
  required final String id,

  /// The one that people copy in one app and paste in the other.
  required final String code,
}) with _$PixCharge;
