import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../app_prefs.dart';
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
  late final _name = TextEditingController(text: widget.profile?.name ?? '');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _named =>
      _name.text.trim().isEmpty ? 'My preset' : _name.text.trim();

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsBlock(
          title: 'NAME',
          child: TextField(
            controller: _name,
            autofocus: p == null,
            style: EncoreText.sans(size: 14),
            onChanged: (v) {
              if (p != null && v.trim().isNotEmpty) {
                _p.update(() => p.name = v.trim());
              }
            },
            decoration: InputDecoration(
              hintText: 'Rehearsal',
              isDense: true,
              filled: true,
              fillColor: EncoreColors.white(0.06),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        SettingsBlock(
          title: p == null ? 'WILL SAVE' : 'SETS',
          child: Text(
            p?.summary ??
                'Your current reader, page turning, display and drawing '
                    'settings.',
            style: EncoreText.sans(size: 13.5, color: EncoreColors.white(0.7)),
          ),
        ),
        const SizedBox(height: 20),
        if (p == null)
          AmberButton(
            icon: TablerIcons.device_floppy,
            label: 'Save preset',
            height: 44,
            radius: 12,
            expand: true,
            onTap: () {
              final made = SettingsProfile(_named, 'Your settings from today');
              _p.update(() {
                _p.items.add(made);
                _p.active = made;
              });
              widget.onDone();
            },
          )
        else ...[
          AmberButton(
            icon: TablerIcons.check,
            label: _p.active == p ? 'Applied' : 'Apply ${p.name}',
            height: 44,
            radius: 12,
            expand: true,
            onTap: () => setState(() => _p.update(() => _p.active = p)),
          ),
          const SizedBox(height: 8),
          SoftButton(
            icon: TablerIcons.refresh,
            label: 'Update with current settings',
            height: 40,
            radius: 12,
            onTap: () =>
                _p.update(() => p.summary = 'Your settings from today'),
          ),
          const SizedBox(height: 8),
          SoftButton(
            icon: TablerIcons.trash,
            label: 'Delete preset',
            height: 40,
            radius: 12,
            onTap: () {
              _p.update(() {
                _p.items.remove(p);
                if (_p.active == p) _p.active = null;
              });
              widget.onDone();
            },
          ),
        ],
        const SettingsNote(
          'Applying a preset changes those settings at once. Your current '
          'settings aren\'t kept unless you save them as a preset first.',
        ),
      ],
    );
  }
}
