import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';

/// What the arrow of a button that opens something tells the eyes, in words for
/// who listens. Flutter has a flag for it, but only Android 16 on hears of it,
/// and the iPhone never does.
class const SaysIfOpen({
  /// Null while there is nothing to open.
  required final bool? isOpen,
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: SaidOnce(
      // Only a touch is news. A full row that gets a seat back was closed, and
      // closed it stays: with many people buying, that is all the time.
      news: isOpen ?? false,
      child: Stack(
        fit: .passthrough,
        children: [
          child,
          // After the name of the button, as the readers do.
          if (isOpen case final isOpen?)
            Positioned.fill(
              child: Semantics(
                container: true,
                label: isOpen ? 'expandido' : 'recolhido',
              ),
            ),
        ],
      ),
    ),
  );
}
