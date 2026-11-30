import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../ensemble/widgets/qr_pattern.dart';

/// Nearby device: the paired sample iPad, and Pair new device, which shows
/// a pairing code and QR-like pattern until cancelled.
class NearbyDetails extends StatefulWidget {
  const NearbyDetails({super.key});

  static const pairingCode = '482 913';

  @override
  State<NearbyDetails> createState() => _NearbyDetailsState();
}

class _NearbyDetailsState extends State<NearbyDetails> {
  bool _pairing = false;

  @override
  Widget build(BuildContext context) {
    final muted = EncoreText.sans(size: 12, color: EncoreColors.white(0.5));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: EncoreColors.white(0.05),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              AppIcon(
                TablerIcons.device_ipad,
                size: 15,
                color: EncoreColors.white(0.8),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Luke’s iPad', style: EncoreText.sans(size: 13.5)),
                    Text('Paired · seen 2 min ago', style: muted),
                  ],
                ),
              ),
              const AppIcon(
                TablerIcons.circle_check_filled,
                size: 14,
                color: EncoreColors.emerald,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_pairing)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: EncoreColors.white(0.05),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceAround,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                const QrPattern(seed: 31, size: 120),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Pairing code', style: muted),
                    const SizedBox(height: 4),
                    Text(
                      NearbyDetails.pairingCode,
                      style: EncoreText.sans(
                        size: 28,
                        weight: FontWeight.w700,
                        letterSpacing: 3,
                        color: EncoreColors.amber,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('Waiting for the other device…', style: muted),
                    const SizedBox(height: 10),
                    SoftButton(
                      label: 'Cancel',
                      height: 32,
                      radius: 9,
                      fontSize: 12.5,
                      horizontal: 12,
                      onTap: () => setState(() => _pairing = false),
                    ),
                  ],
                ),
              ],
            ),
          )
        else
          Align(
            alignment: Alignment.centerLeft,
            child: SoftButton(
              label: 'Pair new device',
              icon: TablerIcons.devices,
              height: 36,
              radius: 10,
              fontSize: 13,
              horizontal: 12,
              onTap: () => setState(() => _pairing = true),
            ),
          ),
      ],
    );
  }
}

/// WebDAV folder: server URL and folder fields (not used yet).
class WebDavDetails extends StatelessWidget {
  const WebDavDetails({required this.onTest, super.key});

  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        const _Field(
          label: 'Server',
          hint: 'https://cloud.example.com/dav',
          keyboard: TextInputType.url,
        ),
        const _Field(label: 'Folder', hint: '/Encore Sheets'),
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

/// A labelled one-line text field.
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.hint, this.keyboard});

  final String label;
  final String hint;
  final TextInputType? keyboard;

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
            width: 56,
            child: Text(
              label,
              style: EncoreText.sans(
                size: 12.5,
                color: EncoreColors.white(0.5),
              ),
            ),
          ),
          Expanded(
            child: TextField(
              keyboardType: keyboard,
              cursorColor: EncoreColors.amber,
              style: EncoreText.sans(size: 13.5),
              decoration: InputDecoration.collapsed(
                hintText: hint,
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
