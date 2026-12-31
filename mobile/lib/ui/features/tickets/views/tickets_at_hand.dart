import 'package:flutter/widgets.dart';
import 'package:soldout/ui/features/tickets/view_models/tickets_view_model.dart';

/// Whatever the tab, the tickets are asked for each time that the app comes
/// back: they have to be here before the person is at the door.
class const TicketsAtHand({
  required final TicketsViewModel viewModel,
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  @override
  State<TicketsAtHand> createState() => _TicketsAtHandState();
}

class _TicketsAtHandState extends State<TicketsAtHand> {
  late final AppLifecycleListener _app;

  @override
  void initState() {
    super.initState();
    _app = AppLifecycleListener(onShow: () => widget.viewModel.resume());
  }

  @override
  void dispose() {
    _app.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
