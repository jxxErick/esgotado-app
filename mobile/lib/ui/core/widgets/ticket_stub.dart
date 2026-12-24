import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';

/// The date on the side stub, to be found while the list runs.
class const TicketStub({
  required final String day,
  required final String month,
  required final String time,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: .center,
    spacing: AppSpacing.xs,
    children: [
      Lettering(day, style: AppText.stubDay),
      Lettering(month, style: AppText.stubMonth),
      Lettering(time, style: AppText.stubTime),
    ],
  );
}
