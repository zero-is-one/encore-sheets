import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/window_mode.dart';
import '../restrictions.dart';
import 'passcode_pad.dart';

bool _asking = false;

/// Whether [tool] may be used now: at once when it isn't locked, else after
/// asking for the passcode. This alone doesn't unlock it for longer than
/// the caller's next step; a tool that stays open also calls
/// [Restrictions.open].
///
/// A score window only says it's locked: it can't keep count of wrong tries
/// with the app's other windows.
Future<bool> askPasscode(BuildContext context, LockedTool tool) async {
  if (!Restrictions.shared.locksTool(tool)) return true;
  if (WindowMode.scoreWindow) {
    final l10n = context.l10n;
    showAppToast(context, l10n.readerToolLocked(tool.label(l10n)));
    return false;
  }
  if (_asking) return false;
  _asking = true;
  try {
    final right = await showDialog<bool>(
      context: context,
      builder: (context) => _PasscodeDialog(tool: tool),
    );
    return right ?? false;
  } finally {
    _asking = false;
  }
}

class _PasscodeDialog extends StatelessWidget {
  const _PasscodeDialog({required this.tool});

  final LockedTool tool;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: EncoreColors.ink,
      insetPadding: const EdgeInsets.all(16),
      contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      actionsAlignment: MainAxisAlignment.center,
      // A short window scrolls it.
      scrollable: true,
      content: SizedBox(
        width: 280,
        child: PasscodeCheck(
          prompt: l10n.settingsPasscodeOpenTool(tool.label(l10n)),
          onRight: () => Navigator.of(context).pop(true),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            l10n.commonCancel,
            style: EncoreText.sans(size: TextSize.body),
          ),
        ),
      ],
    );
  }
}
