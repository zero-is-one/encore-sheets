import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// While there are no pages to edit, Escape leaves, as it does with them.
class EscapeLeaves extends StatelessWidget {
  const EscapeLeaves({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          Navigator.of(context).maybePop(),
    },
    child: Focus(autofocus: true, child: child),
  );
}
