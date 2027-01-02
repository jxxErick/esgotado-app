import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/focus_ring.dart';

/// A piece of paper that is a single button. Under a finger, the paper itself
/// gets darker.
class const TouchPaper({
  /// All that is written on it, for who listens to the screen.
  required final String label,
  required final VoidCallback onTap,
  required final Widget Function({required bool isPressed}) builder,

  /// One of many, and what it leads to is open beside it. Null when nothing
  /// ever is.
  final bool? isSelected,
  super.key,
}) extends StatefulWidget {
  @override
  State<TouchPaper> createState() => _TouchPaperState();
}

class _TouchPaperState extends State<TouchPaper> {
  final _touch = WidgetStatesController();

  @override
  void dispose() {
    _touch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: widget.isSelected,
    label: widget.label,
    onTap: widget.onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: widget.onTap,
      statesController: _touch,
      highlightColor: const Color(0x00000000),
      child: ListenableBuilder(
        listenable: _touch,
        builder: (_, _) => FocusRing(
          isOn: _touch.value.contains(WidgetState.focused),
          child: widget.builder(
            isPressed: _touch.value.contains(WidgetState.pressed),
          ),
        ),
      ),
    ),
  );
}
