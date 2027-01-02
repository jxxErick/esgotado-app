import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/bottom_area.dart';
import 'package:soldout/ui/features/orders/views/paid_ticket.dart';

/// The payment went through, and the stub comes off: the only party of the app.
class const PaidPage({
  required final Order order,
  required final DateTime now,

  /// The person has just paid. Who opens it later finds the stub on the ground.
  required final bool isNews,

  /// Null while it is not known.
  required final bool? hasTickets,
  required final VoidCallback onSeeTickets,
  super.key,
}) extends StatefulWidget {
  @override
  State<PaidPage> createState() => _PaidPageState();
}

class _PaidPageState extends State<PaidPage> with TickerProviderStateMixin {
  late final AnimationController _arriving;
  late final AnimationController _tearing;

  @override
  void initState() {
    super.initState();
    final start = widget.isNews ? 0.0 : 1.0;
    _arriving = AnimationController(
      vsync: this,
      duration: AppMotion.change,
      // Nothing moves in it, so it is the same for who asked for less motion.
      animationBehavior: .preserve,
      value: start,
    );
    _tearing = AnimationController(
      vsync: this,
      duration: AppMotion.tear,
      value: start,
    );
    if (widget.isNews) unawaited(_play());
  }

  @override
  void dispose() {
    _arriving.dispose();
    _tearing.dispose();
    super.dispose();
  }

  Future<void> _play() async {
    await _arriving.forward();
    unawaited(HapticFeedback.successNotification());
    await _tearing.forward();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _arriving,
    child: Column(
      children: [
        Expanded(
          child: PaidTicket(
            order: widget.order,
            now: widget.now,
            isNews: widget.isNews,
            tearing: MediaQuery.disableAnimationsOf(context)
                ? kAlwaysCompleteAnimation
                : _tearing,
          ),
        ),
        BottomArea(
          isBare: true,
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: AppSpacing.md,
            children: [
              if (_whereTheyAre case final words?)
                // It has its place from the start, for nothing to jump when the
                // tickets arrive.
                Visibility(
                  visible: widget.hasTickets != null,
                  maintainState: true,
                  maintainAnimation: true,
                  maintainSize: true,
                  child: Text(
                    words,
                    textAlign: .center,
                    style: AppText.supportOf(context),
                  ),
                ),
              ActionButton(
                label: 'Ver ingressos',
                onPressed: widget.onSeeTickets,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  String? get _whereTheyAre {
    final Order(ticketEmail: email, :seats) = widget.order;
    final isOne = seats.length == 1;
    return switch (widget.hasTickets ?? true) {
      true when isOne => 'Guardado neste aparelho: abre sem internet.',
      true => 'Guardados neste aparelho: abrem sem internet.',
      false when email == null => null,
      false when isOne => 'Ele também vai por e-mail para $email.',
      false => 'Eles também vão por e-mail para $email.',
    };
  }
}
