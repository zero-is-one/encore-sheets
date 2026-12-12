import 'package:material_ui/material_ui.dart';

import 'encore_colors.dart';

/// Keeps [EncoreColors.highContrast] in step with
/// [MediaQuery.highContrastOf] (the system setting, or Settings ›
/// Accessibility › Higher contrast folded into the MediaQuery above).
///
/// The color tokens are read without a context (painters use them too),
/// so a change rebuilds everything below once.
class HighContrastScope extends StatefulWidget {
  const HighContrastScope({super.key, required this.child});

  final Widget child;

  @override
  State<HighContrastScope> createState() => _HighContrastScopeState();
}

class _HighContrastScopeState extends State<HighContrastScope> {
  @override
  Widget build(BuildContext context) {
    final on = MediaQuery.highContrastOf(context);
    if (on != EncoreColors.highContrast) {
      EncoreColors.highContrast = on;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        void rebuild(Element e) {
          e.markNeedsBuild();
          e.visitChildren(rebuild);
        }

        (context as Element).visitChildren(rebuild);
      });
    }
    return widget.child;
  }
}
