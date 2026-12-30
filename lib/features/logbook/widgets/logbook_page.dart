import 'package:material_ui/material_ui.dart';

import '../../../core/phone.dart';

/// Around the Logbook's tabs on a phone, where everything scrolls
/// together: a [LogbookPage] inside doesn't scroll by itself, and calls
/// [toTop] as it opens.
class LogbookScroll extends InheritedWidget {
  const LogbookScroll({required this.toTop, required super.child, super.key});

  /// Scrolls back to the start of the tab's content.
  final VoidCallback toTop;

  static bool isShared(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LogbookScroll>() != null;

  @override
  bool updateShouldNotify(LogbookScroll old) => false;
}

/// A page of a Logbook tab (its list, an open goal or report): a list of
/// its own, or a part of the phone's one scroll ([LogbookScroll]).
class LogbookPage extends StatefulWidget {
  const LogbookPage({required this.padding, required this.children, super.key});

  final EdgeInsets padding;
  final List<Widget> children;

  @override
  State<LogbookPage> createState() => _LogbookPageState();
}

class _LogbookPageState extends State<LogbookPage> {
  @override
  void initState() {
    super.initState();
    context.getInheritedWidgetOfExactType<LogbookScroll>()?.toTop();
  }

  @override
  Widget build(BuildContext context) => LogbookScroll.isShared(context)
      ? Padding(
          padding: widget.padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: widget.children,
          ),
        )
      : ListView(padding: widget.padding, children: widget.children);
}

/// Total [tiles] (each an [Expanded]) side by side; on an upright phone
/// the first across the full width and the rest in pairs, so their
/// figures aren't cut.
class LogbookTiles extends StatelessWidget {
  const LogbookTiles({required this.tiles, super.key});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    if (!PhoneScreen.upright(context)) return Row(spacing: 12, children: tiles);
    return Column(
      spacing: 10,
      children: [
        Row(children: [tiles.first]),
        for (var i = 1; i < tiles.length; i += 2)
          Row(spacing: 10, children: tiles.skip(i).take(2).toList()),
      ],
    );
  }
}
