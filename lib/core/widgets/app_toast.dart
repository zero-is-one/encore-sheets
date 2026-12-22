import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';

OverlayEntry? _entry;
Timer? _timer;

/// What the toast on screen is about, if it said ([hideToastAbout]).
Object? _about;

/// Stops watching for the toast on screen going stale ([ToastStale]).
VoidCallback? _unwatch;

/// When a toast's button would no longer do what it says: the toast hides
/// once [on] notifies and [stale] is true.
typedef ToastStale = ({Listenable on, bool Function() stale});

/// A button on a toast.
typedef ToastAction = ({String label, VoidCallback onTap});

/// How long a toast with a button stays: long enough to reach it on a tablet.
const undoToastDuration = Duration(seconds: 7);

/// Shows a short message near the bottom of the screen for a moment, over
/// whatever is open (one at a time). Ignores touches.
void showAppToast(BuildContext context, String message) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay != null) showAppToastIn(overlay, message);
}

/// [showAppToast] in [overlay], for callers above the app's navigator.
void showAppToastIn(
  OverlayState overlay,
  String message, {
  Duration duration = const Duration(milliseconds: 2200),
}) => _show(overlay, duration, IgnorePointer(child: _Pill(message: message)));

/// Shows [message] ("Bookmark deleted") with an Undo button, for a delete
/// that happened at once. Tapping Undo calls [onUndo] and hides the toast;
/// the next toast, or the timeout, makes the delete final. [more] is a
/// second button after it; [about]: see [hideToastAbout]; [until]: see
/// [ToastStale].
void showUndoToast(
  BuildContext context,
  String message,
  VoidCallback onUndo, {
  ToastAction? more,
  Object? about,
  ToastStale? until,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  showActionToastIn(
    overlay,
    message,
    action: context.l10n.commonUndo,
    onAction: onUndo,
    more: more,
    about: about,
    until: until,
  );
}

/// Shows [message] in [overlay] with a button, long enough to reach it.
/// Tapping the button hides the toast, then calls [onAction]. [more] is a
/// second button after it; [about]: see [hideToastAbout].
void showActionToastIn(
  OverlayState overlay,
  String message, {
  required String action,
  required VoidCallback onAction,
  ToastAction? more,
  Object? about,
  ToastStale? until,
}) {
  late final OverlayEntry entry;
  ToastAction hiding(String label, VoidCallback onTap) => (
    label: label,
    onTap: () {
      _hide(entry);
      onTap();
    },
  );
  entry = _show(
    overlay,
    undoToastDuration,
    _Pill(
      message: message,
      actions: [
        hiding(action, onAction),
        if (more != null) hiding(more.label, more.onTap),
      ],
    ),
  );
  _about = about;
  if (until == null) return;
  void check() {
    if (until.stale()) _hide(entry);
  }

  until.on.addListener(check);
  _unwatch = () => until.on.removeListener(check);
}

/// Hides the toast on screen if it was shown with this [about]: its button
/// would no longer do what it says. Any other stays.
void hideToastAbout(Object about) {
  if (_entry case final entry? when _about == about) _hide(entry);
}

OverlayEntry _show(OverlayState overlay, Duration duration, Widget pill) {
  _timer?.cancel();
  _stopWatching();
  _entry?.remove();
  final entry = OverlayEntry(
    builder: (context) => Positioned(
      left: 24,
      right: 24,
      bottom: 96 + MediaQuery.paddingOf(context).bottom,
      child: Center(child: pill),
    ),
  );
  _entry = entry;
  _about = null;
  overlay.insert(entry);
  _timer = Timer(duration, () => _hide(entry));
  return entry;
}

void _hide(OverlayEntry entry) {
  if (_entry != entry) return;
  _timer?.cancel();
  _stopWatching();
  entry.remove();
  _entry = null;
}

void _stopWatching() {
  _unwatch?.call();
  _unwatch = null;
}

class _Pill extends StatelessWidget {
  const _Pill({required this.message, this.actions = const []});

  final String message;
  final List<ToastAction> actions;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      message,
      textAlign: TextAlign.center,
      style: EncoreText.sans(size: TextSize.footnote, weight: FontWeight.w500),
    );
    return Material(
      type: MaterialType.transparency,
      child: Container(
        padding: EdgeInsetsDirectional.fromSTEB(
          16,
          actions.isEmpty ? 9 : 4,
          actions.isEmpty ? 16 : 6,
          actions.isEmpty ? 9 : 4,
        ),
        decoration: BoxDecoration(
          color: EncoreColors.ink.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: EncoreColors.border),
        ),
        child: actions.isEmpty
            ? text
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: text),
                  const SizedBox(width: 8),
                  for (final a in actions)
                    TextButton(
                      onPressed: a.onTap,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(56, 40),
                        foregroundColor: EncoreColors.amber,
                      ),
                      child: Text(
                        a.label,
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          weight: FontWeight.w600,
                          color: EncoreColors.amber,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
