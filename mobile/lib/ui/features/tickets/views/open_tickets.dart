import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/features/tickets/views/page_dots.dart';
import 'package:soldout/ui/features/tickets/views/ticket_page.dart';
import 'package:soldout/ui/features/tickets/views/ticket_position.dart';

/// The tickets for one event, one on each page. It opens on the first one that
/// nobody used: the friend may already be in.
class const OpenTickets({
  required final EventTickets event,
  required final DateTime now,
  required final VoidCallback onClose,
  super.key,
}) extends StatefulWidget {
  @override
  State<OpenTickets> createState() => _OpenTicketsState();
}

class _OpenTicketsState extends State<OpenTickets> {
  /// The poster goes behind both bars of the system.
  static const _onPoster = SystemUiOverlayStyle(
    systemNavigationBarColor: Color(0x00000000),
    systemNavigationBarIconBrightness: .light,
    systemNavigationBarContrastEnforced: false,
  );

  late final PageController _pages;
  late int _current;

  @override
  void initState() {
    super.initState();
    _current = widget.event.firstOfUse;
    _pages = PageController(initialPage: _current);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// After the last one comes the first.
  void _showNext() {
    final next = (_current + 1) % widget.event.tickets.length;
    if (MediaQuery.disableAnimationsOf(context)) return _pages.jumpToPage(next);
    _pages.animateToPage(next, duration: AppMotion.page, curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final OpenTickets(:event, :now, :onClose) = widget;
    final count = event.tickets.length;
    return AnnotatedRegion(
      value: _onPoster,
      child: Scaffold(
        backgroundColor: AppColors.vermilion,
        appBar: AdaptiveBar(
          title: event.title,
          isOnPoster: true,
          isEnd: true,
          onBack: onClose,
          actions: [
            if (count > 1)
              TicketPosition(
                current: _current,
                count: count,
                onNext: _showNext,
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          left: false,
          right: false,
          minimum: const .only(bottom: AppSpacing.md),
          child: Column(
            children: [
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (page) => setState(() => _current = page),
                  children: [
                    for (final ticket in event.tickets)
                      TicketPage(
                        key: ValueKey(ticket.id),
                        ticket: ticket,
                        event: event,
                        now: now,
                      ),
                  ],
                ),
              ),
              if (count > 1) PageDots(current: _current, count: count),
            ],
          ),
        ),
      ),
    );
  }
}
