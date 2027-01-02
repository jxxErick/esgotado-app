import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/link_button.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';

/// Lets the person put the phone away: it calls when the turn comes. Or it says
/// why it cannot, and when to be back.
class const TurnNoticeArea({
  required final NoticeStatus status,

  /// Of the turn.
  required final String hour,

  /// The phone is asking the person if it may.
  required final bool isAsking,
  required final VoidCallback onTurnOn,
  required final VoidCallback onTurnOff,
  required final VoidCallback onBeOnTime,
  required final VoidCallback onOpenSettings,
  super.key,
}) extends StatefulWidget {
  @override
  State<TurnNoticeArea> createState() => _TurnNoticeAreaState();
}

class _TurnNoticeAreaState extends State<TurnNoticeArea> {
  static const _canLeave = 'Pode fechar o app: seu lugar continua guardado.';
  static const Key _news = ValueKey('news');

  /// The button that was touched gives its place to another one, elsewhere. To
  /// a screen reader they are the same, and it stays there. If the one under it
  /// were gone, it would go back to the top of the page.
  final GlobalKey _button = GlobalKey();

  NoticeStatus get _status => widget.status;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: AppSpacing.md,
    children: [
      if (_status case .off || .unasked)
        _asTheSame(
          ActionButton(
            label: 'Avise quando for a minha vez',
            icon: .bell,
            working: widget.isAsking ? 'Ligando o aviso…' : null,
            onPressed: widget.onTurnOn,
          ),
        ),
      _wayOutBeside(
        context,
        // Only what comes of a touch. The hour changes by itself, and little.
        SaidOnce(news: _status, isAnswer: true, child: _words(context)),
      ),
      ...switch (_status) {
        .off || .unasked => const [],
        .on => [_soft(context, _canLeave)],
        .late => [
          _soft(
            context,
            'O Android pode atrasar o aviso em 1 hora ou mais, e o seu passe '
            'vale 15 minutos.',
          ),
          _atTheEdge(
            LinkButton(
              label: 'Deixar avisar na hora',
              onPressed: widget.onBeOnTime,
            ),
          ),
        ],
        .blocked => [
          _atTheEdge(
            _asTheSame(
              LinkButton(
                label: 'Abrir os ajustes',
                onPressed: widget.onOpenSettings,
              ),
            ),
          ),
        ],
      },
    ],
  );

  Widget _asTheSame(Widget button) =>
      MergeSemantics(key: _button, child: button);

  /// How it stands now.
  Widget _words(BuildContext context) => switch (_status) {
    .off || .unasked => Text(
      _canLeave,
      // To the eye, the button that is back says it.
      semanticsLabel: 'Aviso desligado. $_canLeave',
      style: AppText.supportOf(context),
    ),
    .on || .late => Row(
      spacing: AppSpacing.sm,
      children: [
        const AdaptiveIcon(.bell),
        Expanded(
          child: Text(
            'Aviso ligado para as ${widget.hour}',
            style: AppText.bodyOf(context).strong,
          ),
        ),
      ],
    ),
    .blocked => Text(
      'Os avisos estão bloqueados neste aparelho. Volte às ${widget.hour}, ou '
      'deixe o app aberto nesta tela.',
    ),
  };

  /// The [words] stay where they are when the button goes, for what is new in
  /// them to be heard.
  Widget _wayOutBeside(BuildContext context, Widget words) {
    final off = _status.isComing
        ? _asTheSame(LinkButton(label: 'Desligar', onPressed: widget.onTurnOff))
        : null;
    return AppText.isLargeOf(context)
        ? Column(
            key: _news,
            crossAxisAlignment: .start,
            children: [words, ?off],
          )
        : Row(
            key: _news,
            spacing: AppSpacing.md,
            children: [
              Expanded(child: words),
              ?off,
            ],
          );
  }

  Widget _soft(BuildContext context, String words) =>
      Text(words, style: AppText.supportOf(context));

  Widget _atTheEdge(Widget link) => Align(alignment: .centerLeft, child: link);
}
