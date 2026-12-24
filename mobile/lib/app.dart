import 'package:material_ui/material_ui.dart';

class const SoldoutApp({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const MaterialApp(
    title: 'Esgotado',
    debugShowCheckedModeBanner: false,
    home: Scaffold(body: Center(child: Text('Esgotado'))),
  );
}
