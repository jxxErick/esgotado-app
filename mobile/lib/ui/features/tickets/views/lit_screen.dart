import 'package:flutter/widgets.dart';

/// While it is on the page the screen is lit, for a camera to read what it has.
/// However the page goes away, the light goes back to what it was.
class const LitScreen({
  required final VoidCallback onLight,
  required final VoidCallback onDim,
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  @override
  State<LitScreen> createState() => _LitScreenState();
}

class _LitScreenState extends State<LitScreen> {
  @override
  void initState() {
    super.initState();
    widget.onLight();
  }

  @override
  void dispose() {
    widget.onDim();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
