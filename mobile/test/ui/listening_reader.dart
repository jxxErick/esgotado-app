import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// Hears what a phone says by itself, with no touch, and as Android does it:
/// the words of a live region, if they change while it is one. Of words that
/// were there before it became one, Android says nothing.
class ListeningReader(WidgetTester tester) {
  this {
    _listen();
    _page.addListener(_listen);
    addTearDown(() => _page.removeListener(_listen));
  }

  final SemanticsOwner _page =
      tester.binding.renderViews.single.owner!.semanticsOwner!;

  /// Of each piece that the phone has now.
  Map<int, String> _words = const {};
  final List<String> _heard = [];

  /// Since the last time that someone asked. At first, also what the page said
  /// as it came.
  List<String> heard() {
    final heard = [..._heard];
    _heard.clear();
    return heard;
  }

  void _listen() {
    final words = <int, String>{};
    bool visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      words[node.id] = data.label;
      final hasChanged = data.label != (_words[node.id] ?? '');
      if (data.flagsCollection.isLiveRegion && hasChanged) {
        _heard.add(data.label.trim());
      }
      if (!node.mergeAllDescendantsIntoThisNode) node.visitChildren(visit);
      return true;
    }

    if (_page.rootSemanticsNode case final root?) visit(root);
    _words = words;
  }
}
