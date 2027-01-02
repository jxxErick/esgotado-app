import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/bottom_area.dart';
import 'package:soldout/ui/core/widgets/side_area.dart';

/// A screen with a single thing to do in it: what there is to read, and what
/// moves it forward, always in sight.
class const ActionScaffold({
  required final AdaptiveBar bar,
  required final Widget page,

  /// Null while there is nothing to do.
  required final Widget? action,

  /// The action has a column of its own at the right, and not an area below. It
  /// is there even with nothing in it yet: the page does not change its width
  /// when the rest comes.
  required final bool isBeside,

  /// What helps to decide, in the column with the action. With no column, its
  /// place is in the page.
  final Widget? aside,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: .stretch,
    children: [
      // The page is always at the same place, and turning the phone keeps it.
      Expanded(
        child: _Half(
          child: MediaQuery.removePadding(
            context: context,
            removeRight: isBeside,
            child: Scaffold(
              appBar: bar,
              body: page,
              bottomNavigationBar: switch (action) {
                final action? when !isBeside => BottomArea(child: action),
                _ => null,
              },
            ),
          ),
        ),
      ),
      if (isBeside)
        _Half(
          child: SideArea(action: action, aside: aside, barPaper: bar.paper),
        ),
    ],
  );
}

/// Who listens to the screen, or goes through it with a keyboard, gets to the
/// end of one side before the other starts.
class const _Half({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: FocusTraversalGroup(child: child),
  );
}
