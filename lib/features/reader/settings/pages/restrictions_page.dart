import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../restrictions.dart';
import '../settings_rows.dart';
import 'passcode_pad.dart';
import 'settings_controls.dart';

/// Settings › More › Restrictions, for a shared school or orchestra
/// tablet: set a passcode, then lock annotations and on-page edits,
/// imports and sharing, and external connections. While anything is
/// locked, the Tools menu shows a lock and a locked tool asks for the
/// passcode. Changing restrictions asks for it too, also once the app has
/// been in the background.
class RestrictionsPage extends StatefulWidget {
  const RestrictionsPage({super.key});

  @override
  State<RestrictionsPage> createState() => _RestrictionsPageState();
}

enum _Step { idle, set, confirm, unlock }

class _RestrictionsPageState extends State<RestrictionsPage> {
  final _r = Restrictions.shared;
  late var _step = _r.any ? _Step.unlock : _Step.idle;
  String? _first;
  String? _error;

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (_r.any) setState(() => _step = _Step.unlock);
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _entered(String code) => setState(() {
    _error = null;
    switch (_step) {
      case _Step.set:
        _first = code;
        _step = _Step.confirm;
      case _Step.confirm:
        if (code == _first) {
          _r.update(() => _r.passcode = code);
          _step = _Step.idle;
        } else {
          _error = context.l10n.settingsPasscodeMismatch;
          _step = _Step.set;
        }
      case _Step.unlock || _Step.idle:
        break;
    }
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (_step) {
      case _Step.set:
        return PasscodePad(
          prompt: l10n.settingsPasscodeChoose,
          error: _error,
          onDone: _entered,
        );
      case _Step.confirm:
        return PasscodePad(
          prompt: l10n.settingsPasscodeConfirm,
          onDone: _entered,
        );
      case _Step.unlock:
        return PasscodeCheck(
          prompt: l10n.settingsPasscodeUnlock,
          onRight: () => setState(() => _step = _Step.idle),
        );
      case _Step.idle:
        break;
    }
    final set = _r.passcode != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l10n.settingsGroupPasscode,
          rows: [
            SettingsRow(
              icon: TablerIcons.lock_password,
              label: set ? l10n.settingsPasscode : l10n.settingsSetPasscode,
              value: set ? l10n.commonOn : null,
              action: set ? l10n.settingsPasscodeChange : null,
              opens: !set,
              onTap: () => setState(() => _step = _Step.set),
            ),
          ],
        ),
        SettingsGroup(
          title: l10n.settingsGroupLock,
          rows: [
            for (final r in Restriction.values)
              SettingsRow(
                icon: switch (r) {
                  Restriction.annotations => TablerIcons.brush,
                  Restriction.importShare => TablerIcons.file_import,
                  Restriction.connections => TablerIcons.plug_connected,
                },
                label: r.label(l10n),
                toggle: _r.locked.contains(r),
                onToggle: () {
                  if (!set) {
                    setState(() => _step = _Step.set);
                    return;
                  }
                  setState(
                    () => _r.update(
                      () => _r.locked.contains(r)
                          ? _r.locked.remove(r)
                          : _r.locked.add(r),
                    ),
                  );
                },
              ),
          ],
        ),
        if (set)
          SettingsGroup(
            title: l10n.settingsGroupTurnOff,
            rows: [
              SettingsRow(
                icon: TablerIcons.lock_open,
                label: l10n.settingsRemovePasscode,
                action: l10n.settingsPasscodeRemoveAction,
                onTap: () async {
                  final ok = await confirmDestructive(
                    context,
                    title: l10n.settingsRemovePasscodeTitle,
                    body: l10n.settingsRemovePasscodeBody,
                    action: l10n.settingsPasscodeRemoveAction,
                  );
                  // The app was hidden with this open: the passcode is asked
                  // for again first.
                  if (!ok || !mounted || _step != _Step.idle) return;
                  setState(
                    () => _r.update(() {
                      _r.passcode = null;
                      _r.locked.clear();
                    }),
                  );
                },
              ),
            ],
          ),
        SettingsNote(l10n.settingsRestrictionsNote),
      ],
    );
  }
}
