import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The small wheel of each system, in the color of the words beside it.
class const AdaptiveSpinner({super.key}) extends StatelessWidget {
  static const _size = 18.0;

  @override
  Widget build(BuildContext context) {
    final color = DefaultTextStyle.of(context).style.color;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: _size,
        child: switch (Theme.of(context).platform) {
          .iOS ||
          .macOS => CupertinoActivityIndicator(color: color, radius: _size / 2),
          _ => CircularProgressIndicator(color: color, strokeWidth: 2),
        },
      ),
    );
  }
}
