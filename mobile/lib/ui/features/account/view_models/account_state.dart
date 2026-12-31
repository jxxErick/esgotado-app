import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/session.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

part 'account_state.freezed.dart';

@freezed
class const AccountState({
  /// Null when nobody is in.
  final Session? session,

  /// The door that the person took, until it leads somewhere.
  final SignInPage? opened,

  /// Why the last try did not work.
  final Failure? failure,

  /// How many orders wait for a Pix, as far as this phone knows.
  final int unpaid = 0,

  /// Whether the person waits for the turn of some event.
  final bool isInLine = false,
}) with _$AccountState;
