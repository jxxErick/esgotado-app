import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Tells something that asks for nothing, on a strip that leaves by itself. The
/// newest one takes the place of the others.
void showPassingNotice(BuildContext context, String words) =>
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: _SeenThenHeard(words: words)));

/// The strip often comes together with another screen. A screen reader goes
/// straight to the title of that one, and stops whatever it was saying: words
/// given to it at once would be lost.
class const _SeenThenHeard({required final String words})
    extends StatefulWidget {
  @override
  State<_SeenThenHeard> createState() => _SeenThenHeardState();
}

class _SeenThenHeardState extends State<_SeenThenHeard> {
  static const _titleComesFirst = Duration(seconds: 1);

  late final Timer _wait;
  bool _isHeard = false;

  @override
  void initState() {
    super.initState();
    _wait = Timer(_titleComesFirst, () => setState(() => _isHeard = true));
  }

  @override
  void dispose() {
    _wait.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(excluding: !_isHeard, child: Text(widget.words));
}
