import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';
import '../unsaved_work.dart';

/// The question on screen, and where.
(OverlayState, OverlayEntry)? _shown;

/// The app was to close, but the latest changes couldn't be saved: over
/// everything in [overlay], offers to try again or to close anyway. Escape
/// or a tap beside it stays in the app. False when there's nowhere to ask.
///
/// Not a route: saving again may close the screen under it (Rearrange),
/// which would take this away instead.
bool askCloseUnsaved(OverlayState? overlay) {
  if (overlay == null || !overlay.mounted) return false;
  if (_shown case (final at, _) when at == overlay) return true;
  final entry = OverlayEntry(
    builder: (_) => _CloseUnsaved(
      onStay: () {
        final shown = _shown?.$2;
        _shown = null;
        shown?.remove();
      },
    ),
  );
  _shown = (overlay, entry);
  overlay.insert(entry);
  return true;
}

class _CloseUnsaved extends StatefulWidget {
  const _CloseUnsaved({required this.onStay});

  final VoidCallback onStay;

  @override
  State<_CloseUnsaved> createState() => _CloseUnsavedState();
}

class _CloseUnsavedState extends State<_CloseUnsaved> {
  bool _saving = false;

  Future<void> _tryAgain() async {
    setState(() => _saving = true);
    final saved = await UnsavedWork.trySaving();
    if (saved) return UnsavedWork.close();
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onStay,
      },
      child: FocusScope(
        autofocus: true,
        child: Stack(
          children: [
            ModalBarrier(color: Colors.black54, onDismiss: widget.onStay),
            AlertDialog(
              backgroundColor: EncoreColors.ink,
              title: Text(
                l10n.closeUnsavedTitle,
                style: EncoreText.serif(size: TextSize.headline),
              ),
              content: Text(
                l10n.closeUnsavedBody,
                style: EncoreText.sans(
                  size: TextSize.body,
                  color: EncoreColors.textSecondary,
                ),
              ),
              actions: [
                // Always there, also while a save that hangs is tried.
                TextButton(
                  onPressed: () => unawaited(UnsavedWork.close()),
                  child: Text(
                    l10n.closeUnsavedAnyway,
                    style: EncoreText.sans(
                      size: TextSize.body,
                      color: EncoreColors.rose,
                    ),
                  ),
                ),
                TextButton(
                  autofocus: true,
                  onPressed: _saving ? null : () => unawaited(_tryAgain()),
                  child: Text(
                    l10n.commonRetry,
                    style: EncoreText.sans(
                      size: TextSize.body,
                      color: _saving ? EncoreColors.textTertiary : null,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
