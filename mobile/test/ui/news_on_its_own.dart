import 'package:flutter_test/flutter_test.dart';

/// What a screen reader says by itself, as soon as it changes, is a thing of
/// its own.
///
/// Unless it is told otherwise, Flutter may join it to all that is around: a
/// touch anywhere on the page would say it again.
class const NewsOnItsOwn() extends AccessibilityGuideline {
  @override
  String get description => 'What is said by itself should be on its own';

  @override
  Evaluation evaluate(WidgetTester tester) {
    final joined = find.semantics.byPredicate(
      (node) =>
          node.getSemanticsData().flagsCollection.isLiveRegion &&
          node.hasChildren &&
          !node.mergeAllDescendantsIntoThisNode,
    );
    return [
      for (final node in joined.evaluate())
        Evaluation.fail('"${node.label}" is joined to what is around it\n'),
    ].fold(const Evaluation.pass(), (all, one) => all + one);
  }
}
