import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';
import 'package:soldout/ui/core/widgets/lettering.dart';
import 'package:soldout/ui/core/widgets/ticket_paper.dart';
import 'package:soldout/ui/core/widgets/ticket_stub.dart';

import '../../on_both_phones.dart';

Future<void> main() async {
  await goldenTest(
    'the tickets',
    fileName: 'ticket_paper',
    builder: () => onBothPhones({
      'in a list': const TicketPaper(
        body: _Body('Noite do Rock'),
        stub: TicketStub(day: '16', month: 'Jan', time: '21:00'),
      ),
      'in a list, sold out': TicketPaper(
        stubColor: .black,
        body: const _Body('Riso Solto'),
        stub: Center(child: Lettering('Esgotado', style: AppText.stubTime)),
      ),
      'white': const TicketPaper(
        tearsDown: true,
        stubColor: .white,
        body: _Body('4.812º'),
        stub: _Words('Sua vez por volta das 10:20'),
      ),
      'vermilion': const TicketPaper(
        tearsDown: true,
        bodyColor: .vermilion,
        body: _Body('Noite do Rock'),
        stub: _Words('2 ingressos'),
      ),
      'a page': const PosterPaper(child: _Body('Noite do Rock')),
    }),
  );

  await goldenTest(
    'the stub that comes off',
    fileName: 'tearing_ticket',
    builder: () => onBothPhones({
      for (final (name, moment) in const [
        ('whole', 0.0),
        ('giving way', 0.25),
        ('falling', 0.45),
        ('torn', 1.0),
      ])
        name: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: TearingTicket(
            tearing: AlwaysStoppedAnimation(moment),
            body: const _Body('Noite do Rock'),
            stub: const _Words('2 ingressos'),
          ),
        ),
    }),
  );

  testWidgets('nothing moves around the stub that falls', (tester) async {
    Future<Rect> around(double moment) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.of(.android),
          home: Center(
            child: TearingTicket(
              tearing: AlwaysStoppedAnimation(moment),
              body: const _Body('Noite do Rock'),
              stub: const _Words('2 ingressos'),
            ),
          ),
        ),
      );
      return tester.getRect(find.byType(TearingTicket));
    }

    expect(await around(0), await around(1));
  });

  testWidgets('the stub is as tall as the body, whatever the body has', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(.android),
        home: const Align(
          alignment: Alignment.topLeft,
          child: TicketPaper(
            body: SizedBox(height: 173.4),
            stub: SizedBox.expand(key: Key('stub')),
          ),
        ),
      ),
    );

    expect(
      tester.getSize(find.byKey(const Key('stub'))),
      const Size(AppSizes.stub, 173.4),
    );
  });

  testWidgets('is read from the body to the stub', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(.android),
        home: const Center(
          child: TicketPaper(
            tearsDown: true,
            body: _Words('Noite do Rock'),
            stub: _Words('2 ingressos'),
          ),
        ),
      ),
    );

    expect(
      tester.semantics
          .simulatedAccessibilityTraversal()
          .map((node) => node.label)
          .where((label) => label.isNotEmpty),
      ['Noite do Rock', '2 ingressos'],
    );
  });
}

class const _Body(final String title) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const .symmetric(horizontal: 14, vertical: 15),
    child: Column(
      crossAxisAlignment: .start,
      spacing: AppSpacing.xs,
      children: [
        Lettering(title, style: AppText.poster.copyWith(fontSize: 44)),
        Text('Sábado, 16 de janeiro', style: AppText.bodyOf(context).strong),
        const Text('Arena Recife, Recife'),
      ],
    ),
  );
}

class const _Words(final String words) extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const .all(AppSpacing.xl), child: Text(words));
}
