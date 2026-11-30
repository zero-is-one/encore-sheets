import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';

OverlayEntry? _entry;
Timer? _timer;

/// Shows a short message near the bottom of the screen for a moment, over
/// whatever is open (one at a time). Ignores touches.
void showAppToast(BuildContext context, String message) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay != null) showAppToastIn(overlay, message);
}

/// [showAppToast] in [overlay], for callers above the app's navigator.
void showAppToastIn(OverlayState overlay, String message) {
  _timer?.cancel();
  _entry?.remove();
  final entry = OverlayEntry(
    builder: (context) => Positioned(
      left: 24,
      right: 24,
      bottom: 96 + MediaQuery.paddingOf(context).bottom,
      child: IgnorePointer(
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: EncoreColors.ink.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: EncoreColors.white(0.1)),
            ),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: EncoreText.sans(size: 12.5, weight: FontWeight.w500),
            ),
          ),
        ),
      ),
    ),
  );
  _entry = entry;
  overlay.insert(entry);
  _timer = Timer(const Duration(milliseconds: 2200), () {
    if (_entry == entry) {
      entry.remove();
      _entry = null;
    }
  });
}
