import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/pix_charge.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/core/widgets/qr_drawing.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';

/// Nobody reads a code with the phone that shows it, so it is folded.
class const PixOnOtherPhone({required final PixCharge pix, super.key})
    extends StatefulWidget {
  @override
  State<PixOnOtherPhone> createState() => _PixOnOtherPhoneState();
}

class _PixOnOtherPhoneState extends State<PixOnOtherPhone> {
  /// Enough for a camera at an arm's length.
  static const _size = 264.0;

  var _isOpen = false;

  @override
  Widget build(BuildContext context) => RuledList(
    isClosed: true,
    children: [
      Column(
        crossAxisAlignment: .stretch,
        children: [
          MergeSemantics(
            child: Semantics(
              expanded: _isOpen,
              child: ListRow(
                label: 'Pagar com outro celular',
                value: 'QR',
                icon: _isOpen ? .fold : .options,
                onTap: () => setState(() => _isOpen = !_isOpen),
              ),
            ),
          ),
          if (_isOpen)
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
