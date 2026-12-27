import 'package:flutter_test/flutter_test.dart';

/// What a screen reader stops at, or says by itself, is a thing of its own.
///
/// Unless it is told otherwise, Flutter may join the words to all that is
/// around them. The reader would draw its frame around the buttons too, and a
/// touch anywhere on the page would say a notice again.
///
/// The name of a window is not one of these things. It is heard when the window
/// opens, has all of it inside, and no reader stops at it.
class const EachOnItsOwn() extends AccessibilityGuideline {
  @override
  String get description => 'What a reader says should be on its own';

  @override
  Evaluation evaluate(WidgetTester tester) {
    final joined = find.semantics.byPredicate((node) {
      final flags = node.getSemanticsData().flagsCollection;
      return (node.label.isNotEmpty || flags.isLiveRegion) &&
          node.hasChildren &&
          !node.mergeAllDescendantsIntoThisNode &&
          !flags.scopesRoute;
    });
    return [
      for (final node in joined.evaluate())
        Evaluation.fail('"${node.label}" is joined to what is around it\n'),
    ].fold(const Evaluation.pass(), (all, one) => all + one);
  }
}
