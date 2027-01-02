import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/event_category.dart';
import 'package:soldout/domain/models/event_filter.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/paper_chip.dart';
import 'package:soldout/ui/core/widgets/search_field.dart';
import 'package:soldout/ui/features/events/views/event_words.dart';

/// What the list can be narrowed by. It leaves with the list, and comes back as
/// soon as the person looks for it.
class const EventsHeader({
  required final EventFilter filter,
  required final TextEditingController search,
  required final EdgeInsets margins,
  required final ValueChanged<String> onSearch,

  /// Null is all of them.
  required final ValueChanged<EventCategory?> onChooseCategory,
  required final VoidCallback onChooseCity,

  /// With no internet there is nothing to search in: only the city stays.
  required final bool canSearch,
  super.key,
}) extends StatelessWidget {
  /// From this width on, the search goes between the title and the city.
  static const _oneLine = 620.0;

  /// A longer one would only have more paper in it.
  static const _longest = 480.0;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.paper,
    child: Padding(
      // The chips already have some room around them.
      padding: const .only(top: AppSpacing.xs, bottom: 6),
      child: LayoutBuilder(
        builder: (context, room) {
          final width = room.maxWidth - margins.horizontal;
          final isOneLine = width >= _oneLine * AppText.scaleOf(context);
          return Column(
            crossAxisAlignment: .stretch,
            spacing: 6,
            children: [
              if (canSearch && isOneLine)
                Padding(padding: margins, child: _titleAndSearch())
              else ...[
                Padding(padding: margins, child: _title()),
                if (canSearch) Padding(padding: margins, child: _search()),
              ],
              if (canSearch) _categories(),
            ],
          );
        },
      ),
    ),
  );

  Widget _title() => Wrap(
    alignment: .spaceBetween,
    crossAxisAlignment: .center,
    spacing: AppSpacing.md,
    children: [_name(), _city()],
  );

  Widget _titleAndSearch() => Row(
    spacing: AppSpacing.xl,
    children: [
      _name(),
      Expanded(
        child: Align(
          alignment: .centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _longest),
            child: _search(),
          ),
        ),
      ),
      _city(),
    ],
  );

  Widget _name() =>
      Lettering('Esgotado', style: AppText.screenTitle, isTitle: true);

  Widget _search() => SearchField(
    // Turning the phone moves the field, and the keyboard stays with it.
    key: GlobalObjectKey(search),
    label: 'Buscar eventos',
    hint: 'Banda, peça, festival…',
    controller: search,
    onChanged: onSearch,
  );

  Widget _city() => MergeSemantics(
    child: Semantics(
      label: filter.city.isEmpty ? null : 'Cidade',
      child: PaperChip(
        label: filter.city.isEmpty ? 'Cidade' : filter.city,
        before: .place,
        after: .options,
        onPressed: onChooseCity,
      ),
    ),
  );

  /// The row goes from edge to edge: a chip cut in half says there is more.
  Widget _categories() => SingleChildScrollView(
    scrollDirection: .horizontal,
    padding: margins,
    child: Row(
      spacing: AppSpacing.sm,
      children: [
        _category(null),
        for (final category in EventCategory.values) _category(category),
      ],
    ),
  );

  Widget _category(EventCategory? category) => PaperChip(
    label: category?.words ?? 'Tudo',
    isSelected: filter.category == category,
    onPressed: () => onChooseCategory(category),
  );
}
