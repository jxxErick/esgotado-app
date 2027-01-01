import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/widgets/labeled_field.dart';

/// What this gate is called. It is all that tells one from another.
class const GateNameField({
  /// As it was the last time.
  required final String name,
  required final ValueChanged<String> onChanged,
  super.key,
}) extends StatefulWidget {
  @override
  State<GateNameField> createState() => _GateNameFieldState();
}

class _GateNameFieldState extends State<GateNameField> {
  /// The most that the server takes.
  static const _longest = 40;

  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LabeledField(
    label: 'Nome do portão',
    help: 'Aparece para quem ler o mesmo ingresso em outro portão.',
    isSection: true,
    longest: _longest,
    controller: _name,
    onChanged: widget.onChanged,
  );
}
