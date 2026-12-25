import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/plain_text.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/core/widgets/paper_sheet.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';
import 'package:soldout/ui/core/widgets/search_field.dart';
import 'package:soldout/ui/features/events/view_models/events_view_model.dart';

/// Where to go out. The server only knows whole names, so the cities that have
/// events are here to be touched.
class const CitySheet({
  required final EventsViewModel viewModel,

  /// An empty one is all of them.
  required final ValueChanged<String> onChoose,
  super.key,
}) extends StatefulWidget {
  @override
  State<CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<CitySheet> {
  final _typed = TextEditingController();

  EventsViewModel get _viewModel => widget.viewModel;

  String get _name => _typed.text.trim();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_typed, _viewModel.loadCities]),
    builder: (context, _) {
      final cities = _viewModel.citiesLike(_name);
      return PaperSheet(
        title: 'Cidade',
        isTall: true,
        head: SearchField(
          label: 'Cidade',
          hint: 'Nome da cidade',
          controller: _typed,
          onChanged: (_) {},
          onSubmitted: (_) => _submit(),
        ),
        children: [
          RuledList(
            children: [
              if (_name.isEmpty) _row('Qualquer cidade', city: ''),
              for (final city in cities) _row(city, city: city),
              if (_name.isNotEmpty && !_isAmong(cities))
                _row('Procurar em “$_name”', city: _name),
            ],
          ),
        ],
      );
    },
  );

  bool _isAmong(List<String> cities) =>
      cities.any((city) => city.plain == _name.plain);

  Widget _row(String label, {required String city}) {
    final isCurrent = city.plain == _viewModel.state.filter.city.plain;
    return ListRow(
      label: label,
      isSelected: isCurrent,
      icon: isCurrent ? .chosen : null,
      onTap: () => _choose(city),
    );
  }

  /// The key of the keyboard takes the city when there is only one left.
  void _submit() => _choose(switch (_viewModel.citiesLike(_name)) {
    [final only] when _name.isNotEmpty => only,
    _ => _name,
  });

  void _choose(String city) {
    Navigator.pop(context);
    widget.onChoose(city);
  }
}
