import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/pix_charge.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/bottom_area.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';

/// The two ways to the app of the bank.
class const PixBottom({
  required final PixCharge? pix,
  required final ValueChanged<PixCharge> onOpenBank,
  super.key,
}) extends StatefulWidget {
  @override
  State<PixBottom> createState() => _PixBottomState();
}

class _PixBottomState extends State<PixBottom> {
  static const _untilSeen = Duration(seconds: 2);

  Timer? _seen;

  /// Each copy is news. Null while the button says what it does.
  int? _copies;
  var _count = 0;

  @override
  void dispose() {
    _seen?.cancel();
    super.dispose();
  }

  Future<void> _copy(PixCharge pix) async {
    await Clipboard.setData(ClipboardData(text: pix.code));
    unawaited(HapticFeedback.lightImpact());
    if (!mounted) return;
    _seen?.cancel();
    _seen = Timer(_untilSeen, () => setState(() => _copies = null));
    setState(() => _copies = ++_count);
  }

  @override
  Widget build(BuildContext context) {
    final pix = widget.pix;
    final isCopied = _copies != null;
    return BottomArea(
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: AppSpacing.md,
        children: [
          MergeSemantics(
            child: SaidOnce(
              news: _copies,
              child: ActionButton(
                label: isCopied ? 'Copiado' : 'Copiar código Pix',
                icon: isCopied ? .chosen : .copy,
                onPressed: pix == null ? null : () => unawaited(_copy(pix)),
              ),
            ),
          ),
          ActionButton(
            label: 'Abrir o app do banco (simulado)',
            kind: .secondary,
            icon: .bank,
            onPressed: pix == null ? null : () => widget.onOpenBank(pix),
          ),
        ],
      ),
    );
  }
}
