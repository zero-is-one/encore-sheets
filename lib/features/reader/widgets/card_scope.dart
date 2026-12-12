import 'package:material_ui/material_ui.dart';

/// Keeps keyboard focus and screen readers inside an open card: focus
/// moves into it as it opens and Tab cycles within it, and what's behind
/// it (the page, the controls) is hidden from screen readers. Escape
/// still reaches the reader, which closes the card.
class CardScope extends StatelessWidget {
  const CardScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      FocusScope(autofocus: true, child: BlockSemantics(child: child));
}
