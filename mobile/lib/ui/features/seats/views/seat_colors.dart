import 'dart:ui';

import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';

/// The inks of a seat. They never say it alone: a mark or a word goes along.
extension SeatColors on SeatSituation {
  Color get paper => switch (this) {
    .free => AppColors.card,
    .chosen => AppColors.vermilion,
    .kept => AppColors.blue,
    .held => AppColors.seatHeld,
    .sold => AppColors.seatSold,
  };

  /// Against the paper of the page, the yellow alone would not be seen.
  Color get line => switch (this) {
    .free => AppColors.green,
    .held => AppColors.amber,
    .chosen || .kept || .sold => paper,
  };

  /// What is written, or drawn, inside it.
  Color get ink => switch (this) {
    .free || .held => AppColors.ink,
    .chosen || .kept => AppColors.card,
    .sold => AppColors.inkSoft,
  };

  /// All that is left of it from afar.
  Color get dot => this == .free ? line : paper;
}
