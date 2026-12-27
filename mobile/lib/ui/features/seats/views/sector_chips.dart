import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/sector.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/widgets/paper_chip.dart';

/// The parts of the venue. The open one tells its price, and comes into sight
/// when it was not a touch that opened it.
class const SectorChips({
  required final List<Sector> sectors,
  required final String? openId,
  required final EdgeInsets margins,
  required final ValueChanged<String> onOpen,
  super.key,
}) extends StatefulWidget {
  @override
  State<SectorChips> createState() => _SectorChipsState();
}

class _SectorChipsState extends State<SectorChips> {
  final GlobalKey _open = GlobalKey();

  @override
  void initState() {
    super.initState();
    _bringIntoSight(isInstant: true);
  }

  @override
  void didUpdateWidget(SectorChips old) {
    super.didUpdateWidget(old);
    if (widget.openId == old.openId) return;
    _bringIntoSight(isInstant: MediaQuery.disableAnimationsOf(context));
  }

  void _bringIntoSight({required bool isInstant}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final chip = _open.currentContext;
        if (chip == null) return;
        Scrollable.ensureVisible(
          chip,
          alignment: 0.5,
          duration: isInstant ? .zero : AppMotion.change,
        );
      });

  /// The row goes from edge to edge: a chip cut in half says there is more.
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: .horizontal,
    padding: widget.margins,
    child: Row(
      spacing: AppSpacing.sm,
      children: [for (final sector in widget.sectors) _chip(sector)],
    ),
  );

  Widget _chip(Sector sector) {
    final isOpen = sector.id == widget.openId;
    return PaperChip(
      key: isOpen ? _open : null,
      label: [sector.name, if (isOpen) ?sector.price?.words].join(', '),
      isSelected: isOpen,
      onPressed: () => widget.onOpen(sector.id),
    );
  }
}
