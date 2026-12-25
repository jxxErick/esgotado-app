import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/money.dart';

part 'sector.freezed.dart';

/// A part of the venue where every seat costs the same.
@freezed
class const Sector({
  required final String id,
  required final String name,
  final Money? price,
}) with _$Sector;
