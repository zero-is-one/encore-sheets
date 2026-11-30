import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../app_prefs.dart';
import '../settings_rows.dart';
import 'passcode_pad.dart';
import 'settings_controls.dart';

/// Settings › More › Restrictions, for a shared school or orchestra
/// tablet: set a passcode, then lock annotations and on-page edits,
/// imports and sharing, and external connections. While anything is
/// locked, the Tools menu shows a lock and locked tools don't open.
/// Changing restrictions again asks for the passcode.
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
          _error = "Codes didn't match. Try again.";
          _step = _Step.set;
        }
      case _Step.unlock:
        if (code == _r.passcode) {
          _step = _Step.idle;
        } else {
          _error = 'Wrong passcode';
        }
      case _Step.idle:
        break;
    }
  });

  @override
  Widget build(BuildContext context) {
    switch (_step) {
      case _Step.set:
        return PasscodePad(
          prompt: 'Choose a 4-digit passcode',
          error: _error,
          onDone: _entered,
        );
      case _Step.confirm:
        return PasscodePad(prompt: 'Enter it again', onDone: _entered);
      case _Step.unlock:
        return PasscodePad(
          prompt: 'Enter the passcode to change restrictions',
          error: _error,
          onDone: _entered,
        );
      case _Step.idle:
        break;
    }
    final set = _r.passcode != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'PASSCODE',
          rows: [
            SettingsRow(
              icon: TablerIcons.lock_password,
              label: set ? 'Passcode' : 'Set passcode',
              value: set ? 'On' : null,
              action: set ? 'Change' : null,
              opens: !set,
              onTap: () => setState(() => _step = _Step.set),
            ),
          ],
        ),
        SettingsGroup(
          title: 'LOCK',
          rows: [
            for (final r in Restriction.values)
              SettingsRow(
                icon: switch (r) {
                  Restriction.annotations => TablerIcons.brush,
                  Restriction.importShare => TablerIcons.file_import,
                  Restriction.connections => TablerIcons.plug_connected,
                },
                label: r.label,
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
            title: 'TURN OFF',
            rows: [
              SettingsRow(
                icon: TablerIcons.lock_open,
                label: 'Remove passcode and restrictions',
                action: 'Remove',
                onTap: () => setState(
                  () => _r.update(() {
                    _r.passcode = null;
                    _r.locked.clear();
                  }),
                ),
              ),
            ],
          ),
        const SettingsNote(
          'Locked tools show a lock in the Tools menu and ask for nothing: '
          'a teacher unlocks them here.',
        ),
      ],
    );
  }
}
