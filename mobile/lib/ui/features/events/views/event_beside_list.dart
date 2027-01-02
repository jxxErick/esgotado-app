import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';

/// The open event and, where there is room for the two, the list that it came
/// from. Touching another ticket changes only the side of the event.
class const EventBesideList({
  required final Widget Function({required bool isBesideList}) event,

  /// Asked for only when there is room for it.
  required final WidgetBuilder list,
  super.key,
}) extends StatefulWidget {
  @override
  State<EventBesideList> createState() => _EventBesideListState();
}

class _EventBesideListState extends State<EventBesideList> {
  /// The one of the page is for the event.
  final _listScroll = ScrollController();

  @override
  void dispose() {
    _listScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final window = MediaQuery.of(context);
    final isBesideList = AppSizes.hasListBeside(window.size);
    final listWidth = AppSizes.sideList + window.padding.left;
    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: Row(
        crossAxisAlignment: .stretch,
        children: [
          if (isBesideList)
            _Side(
              order: 2,
              child: SizedBox(
                width: listWidth,
                child: _list(window, width: listWidth),
              ),
            ),
          Expanded(
            child: _Side(
              order: 1,
              child: MediaQuery(
                data: isBesideList
                    ? window
                          .removePadding(removeLeft: true)
                          .resized(window.size.width - listWidth)
                    : window,
                child: widget.event(isBesideList: isBesideList),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(MediaQueryData window, {required double width}) => DecoratedBox(
    position: .foreground,
    decoration: const BoxDecoration(border: Border(right: AppLines.ink)),
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        // The hour and the battery are over both sides, and white because of
        // the poster.
        ColoredBox(
          color: AppColors.vermilion,
          child: SizedBox(height: window.padding.top),
        ),
        Expanded(
          child: MediaQuery(
            data: window
                .removePadding(removeTop: true, removeRight: true)
                .resized(width),
            child: PrimaryScrollController(
              controller: _listScroll,
              // What the app has to say is said once, and by the event.
              child: ScaffoldMessenger(child: Builder(builder: widget.list)),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Who opens an event wants to hear of it, and not of the list again.
class const _Side({required final double order, required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    sortKey: OrdinalSortKey(order),
    child: FocusTraversalOrder(
      order: NumericFocusOrder(order),
      child: FocusTraversalGroup(child: child),
    ),
  );
}

extension on MediaQueryData {
  MediaQueryData resized(double width) =>
      copyWith(size: Size(width, size.height));
}
