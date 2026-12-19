import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Center an entry on the first visit. A lazy sliver may not have built it
/// yet, so use measured rows to approach it and then align the actual row.
void revealCollectionTrack(
  GlobalKey listKey,
  ScrollController controller,
  int index,
) {
  void align(int attempts) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final list = listKey.currentContext?.findRenderObject();
      if (list is! RenderSliverList || !controller.hasClients) return;
      final position = controller.position;
      if (position.isScrollingNotifier.value ||
          !position.hasContentDimensions) {
        return;
      }
      final first = list.firstChild;
      if (first == null || !first.hasSize) return;
      var row = first;
      while (list.indexOf(row) < index) {
        final next = list.childAfter(row);
        if (next == null) break;
        row = next;
      }
      final distance = index - list.indexOf(row);
      final center = RenderAbstractViewport.of(
        row,
      ).getOffsetToReveal(row, 0.5).offset;
      final target = (center + distance * row.size.height)
          .clamp(position.minScrollExtent, position.maxScrollExtent)
          .toDouble();
      if ((target - position.pixels).abs() < 1) return;
      controller.jumpTo(target);
      if (distance != 0 && attempts > 0) align(attempts - 1);
    });
  }

  align(4);
}
