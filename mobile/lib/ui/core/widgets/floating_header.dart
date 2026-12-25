import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A piece at the top of a list. It leaves when the person goes down the list,
/// and comes back as soon as they go up.
class const FloatingHeader({required final Widget child, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      SliverFloatingHeader(child: _KnownSize(child: child));
}

/// Flutter's header asks for the height of its child when the list stops. If
/// the list stops because it has just grown, that is in the middle of a layout,
/// when a debug build does not let anyone ask. This one always answers.
class const _KnownSize({required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderKnownSize();
}

class _RenderKnownSize extends RenderProxyBox {
  Size _known = .zero;

  @override
  Size get size => _known;

  @override
  void performLayout() {
    super.performLayout();
    _known = super.size;
  }
}
