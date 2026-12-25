import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_text.dart';

/// Said after a long wait, for nobody to go away and lose the place.
class const LongWaitNote({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      'Está demorando mais que o normal. Continue por aqui.',
      style: AppText.supportOf(context),
    ),
  );
}
