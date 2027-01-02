import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/pix_charge.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/core/widgets/qr_drawing.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';

/// Nobody reads a code with the phone that shows it, so it is folded. On a
/// tablet it comes open: the app of the bank is usually on the phone.
class const PixOnOtherPhone({required final PixCharge pix, super.key})
    extends StatefulWidget {
  @override
  State<PixOnOtherPhone> createState() => _PixOnOtherPhoneState();
}

class _PixOnOtherPhoneState extends State<PixOnOtherPhone> {
  /// Enough for a camera at an arm's length.
  static const _size = 264.0;

  /// Null until the person touches it.
  bool? _isOpen;

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= AppSizes.wide;
    final isOpen = _isOpen ?? isTablet;
    return RuledList(
      isClosed: true,
      children: [
        Column(
          crossAxisAlignment: .stretch,
          children: [
            MergeSemantics(
              child: Semantics(
                expanded: isOpen,
                child: ListRow(
                  label: 'Pagar com outro aparelho',
                  value: 'QR',
                  icon: isOpen ? .fold : .options,
                  onTap: () => setState(() => _isOpen = !isOpen),
                ),
              ),
            ),
            if (isOpen)
              Padding(
                padding: const .only(bottom: AppSpacing.lg),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _size),
                    child: QrDrawing(
                      data: widget.pix.code,
                      label: 'QR code do Pix',
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
