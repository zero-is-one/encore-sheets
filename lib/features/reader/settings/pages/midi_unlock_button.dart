import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../restrictions.dart';
import 'ask_passcode.dart';

/// Under the note that MIDI setup is locked: asks for the passcode, which
/// opens it until Settings or the score's details close (the reader locks
/// it again then).
class MidiUnlockButton extends StatelessWidget {
  const MidiUnlockButton({super.key});

  Future<void> _unlock(BuildContext context) async {
    if (!await askPasscode(context, LockedTool.midi)) return;
    if (context.mounted) Restrictions.shared.open(LockedTool.midi);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: SoftButton(
        icon: TablerIcons.lock_open,
        label: context.l10n.settingsPasscodeEnter,
        height: 38,
        radius: 10,
        fontSize: 13,
        horizontal: 14,
        onTap: () => unawaited(_unlock(context)),
      ),
    ),
  );
}
