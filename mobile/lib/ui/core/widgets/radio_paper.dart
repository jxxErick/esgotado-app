import 'package:material_ui/material_ui.dart';

/// One choice out of a few that are all in sight, inside a [RadioGroup]. It is
/// drawn by whoever uses it, for each state that it may be in.
class const RadioPaper<T>({
  required final T value,
  required final Widget Function(BuildContext context, Set<WidgetState> states)
  builder,

  /// Off, the choice is made and stays as it is.
  final bool isOn = true,
  super.key,
}) extends StatefulWidget {
  @override
  State<RadioPaper<T>> createState() => _RadioPaperState<T>();
}

class _RadioPaperState<T> extends State<RadioPaper<T>> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawRadio<T>(
    value: widget.value,
    groupRegistry: RadioGroup.maybeOf<T>(context),
    enabled: widget.isOn,
    toggleable: false,
    focusNode: _focus,
    autofocus: false,
    mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
    builder: (context, radio) => widget.builder(context, radio.states),
  );
}
