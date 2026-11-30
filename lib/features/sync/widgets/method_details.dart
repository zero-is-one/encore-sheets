import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../sync_engine.dart';

/// Nearby device: not built yet (see reference/functional-notes.md); a
/// WebDAV folder syncs devices meanwhile.
class NearbyDetails extends StatelessWidget {
  const NearbyDetails({super.key});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppIcon(
        TablerIcons.info_circle,
        size: 13,
        color: EncoreColors.white(0.5),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          'Syncing straight to a nearby device isn\'t available yet. Use a '
          'WebDAV folder (Nextcloud, a NAS…) to keep devices in step.',
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.55)),
        ),
      ),
    ],
  );
}

/// WebDAV folder: server, folder, user name and password, and Test
/// connection.
class WebDavDetails extends StatelessWidget {
  const WebDavDetails({
    required this.settings,
    required this.onTest,
    super.key,
  });

  final SyncSettings settings;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        _Field(
          label: 'Server',
          hint: 'https://cloud.example.com/dav',
          keyboard: TextInputType.url,
          value: s.server,
          onChanged: (v) => s.update(() => s.server = v),
        ),
        _Field(
          label: 'Folder',
          hint: '/Encore Sheets',
          value: s.folder,
          onChanged: (v) => s.update(() => s.folder = v),
        ),
        _Field(
          label: 'User',
          hint: 'Optional',
          value: s.user,
          onChanged: (v) => s.update(() => s.user = v),
        ),
        _Field(
          label: 'Password',
          hint: 'Optional (an app password is best)',
          value: s.password,
          obscure: true,
          onChanged: (v) => s.update(() => s.password = v),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: SoftButton(
            label: 'Test connection',
            icon: TablerIcons.server,
            height: 36,
            radius: 10,
            fontSize: 13,
            horizontal: 12,
            onTap: onTest,
          ),
        ),
      ],
    );
  }
}

/// iCloud Drive: only on Apple devices.
class ICloudDetails extends StatelessWidget {
  const ICloudDetails({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppIcon(
          TablerIcons.info_circle,
          size: 13,
          color: EncoreColors.white(0.5),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'iCloud Drive works on iPad and Mac only. On this tablet, '
            'use Nearby device or a WebDAV folder.',
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.55)),
          ),
        ),
      ],
    );
  }
}

/// A labelled one-line text field, saved as it's typed.
class _Field extends StatefulWidget {
  const _Field({
    required this.label,
    required this.hint,
    required this.value,
    required this.onChanged,
    this.keyboard,
    this.obscure = false,
  });

  final String label;
  final String hint;
  final String value;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboard;
  final bool obscure;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  late final _text = TextEditingController(text: widget.value);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: EncoreColors.white(0.1)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              widget.label,
              style: EncoreText.sans(
                size: 12.5,
                color: EncoreColors.white(0.5),
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: _text,
              keyboardType: widget.keyboard,
              obscureText: widget.obscure,
              autocorrect: false,
              onChanged: widget.onChanged,
              cursorColor: EncoreColors.amber,
              style: EncoreText.sans(size: 13.5),
              decoration: InputDecoration.collapsed(
                hintText: widget.hint,
                hintStyle: EncoreText.sans(
                  size: 13.5,
                  color: EncoreColors.white(0.3),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
