import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/place_words.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/core/widgets/paper_sheet.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';
import 'package:soldout/ui/features/pending/view_models/pending_view_model.dart';
import 'package:soldout/ui/features/pending/views/pending_words.dart';

/// All that was left halfway. Each one says until when, and not how long is
/// left: a screen never has two clocks.
class const PendingSheet({
  required final PendingViewModel viewModel,
  required final ValueChanged<PendingItem> onOpen,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) {
      final items = viewModel.state.items;
      return PaperSheet(
        title: 'Em andamento',
        children: [
          if (items.isEmpty) const Text('Nada mais em andamento.'),
          RuledList(children: [for (final item in items) _row(context, item)]),
        ],
      );
    },
  );

  Widget _row(BuildContext context, PendingItem item) {
    final left = item.expiresAt.difference(viewModel.now);
    return ListRow(
      label: item.wordsWith(left),
      support: item.detailWith(left),
      value: item.place?.ordinal ?? 'até ${item.expiresAt.hourWords}',
      icon: .next,
      onTap: () {
        Navigator.pop(context);
        onOpen(item);
      },
    );
  }
}
