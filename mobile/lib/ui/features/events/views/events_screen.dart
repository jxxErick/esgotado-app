import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/tab_page.dart';

class const EventsScreen({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const TabPage(
    title: 'Esgotado',
    children: [
      Text('Nenhum evento à venda por enquanto. Volte daqui a pouco!'),
    ],
  );
}
