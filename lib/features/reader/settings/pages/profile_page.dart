import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../app_prefs.dart';
import '../prefs_store.dart';
import 'settings_controls.dart';

/// Settings › Setting presets › a preset (or "Save current settings as…" when
/// [profile] is null): its name, what it sets, Apply and Delete. Saving
/// a new one captures the current reader, page-turning and drawing
/// settings. [onDone] returns to the list.
class ProfilePage extends StatefulWidget {
  const ProfilePage({required this.onDone, this.profile, super.key});

  final SettingsProfile? profile;
  final VoidCallback onDone;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _p = Profiles.shared;
  late final _name = TextEditingController(
    text: widget.profile?.nameIn(context.l10n) ?? '',
  );

  /// The name it opened with, empty for a built-in one that has its own:
  /// kept when the field is left empty.
  late final String _before;

  @override
  void initState() {
    super.initState();
    _before = widget.profile?.name ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String _named(AppLocalizations l10n) => _name.text.trim().isEmpty
      ? l10n.settingsPresetDefaultName
      : _name.text.trim();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = widget.profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsBlock(
          title: l10n.settingsGroupName,
          child: TextField(
            controller: _name,
            autofocus: p == null,
            style: EncoreText.sans(size: TextSize.body),
            onChanged: (v) {
              if (p == null) return;
              final name = v.trim();
              _p.update(() => p.name = name.isEmpty ? _before : name);
            },
            decoration: InputDecoration(
              hintText: l10n.settingsPresetNameHint,
              isDense: true,
              filled: true,
              fillColor: EncoreColors.fill,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        SettingsBlock(
          title: p == null
              ? l10n.settingsGroupWillSave
              : l10n.settingsGroupSets,
          child: Text(
            p?.summaryIn(l10n) ?? l10n.settingsPresetWillSaveSummary,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (p == null)
          AmberButton(
            icon: TablerIcons.device_floppy,
            label: l10n.settingsSavePreset,
            height: 44,
            radius: 12,
            expand: true,
            onTap: () {
              _p.saveCurrent(_named(l10n), l10n);
              widget.onDone();
            },
          )
        else ...[
          AmberButton(
            icon: TablerIcons.check,
            label: _p.active == p
                ? l10n.settingsPresetApplied
                : l10n.settingsApplyPreset(p.nameIn(l10n)),
            height: 44,
            radius: 12,
            expand: true,
            onTap: () => setState(() => _p.apply(p)),
          ),
          const SizedBox(height: 8),
          SoftButton(
            icon: TablerIcons.refresh,
            label: l10n.settingsPresetUpdate,
            height: 40,
            radius: 12,
            onTap: () => _p.recapture(p, l10n),
          ),
          const SizedBox(height: 8),
          SoftButton(
            icon: TablerIcons.trash,
            label: l10n.settingsDeletePreset,
            height: 40,
            radius: 12,
            onTap: () {
              final profiles = _p;
              final at = profiles.items.indexOf(p);
              final wasActive = profiles.active == p;
              profiles.update(() {
                profiles.items.remove(p);
                if (wasActive) profiles.active = null;
              });
              showUndoToast(
                context,
                l10n.settingsPresetDeleted(p.nameIn(l10n)),
                () {
                  if (profiles.items.contains(p)) return;
                  profiles.update(() {
                    profiles.items.insert(
                      at.clamp(0, profiles.items.length),
                      p,
                    );
                    if (wasActive && profiles.active == null) {
                      profiles.active = p;
                    }
                  });
                },
              );
              widget.onDone();
            },
          ),
        ],
        SettingsNote(l10n.settingsPresetNote),
      ],
    );
  }
}
