import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_switch.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../scan_models.dart';
import '../scan_namer.dart';

/// Review settings: name, composer, rotate, contrast, black and white, then
/// "Add page" and "Save PDF". A side panel when the window is wide, a
/// block under the page otherwise.
class ScanControls extends StatelessWidget {
  const ScanControls({
    required this.session,
    required this.names,
    required this.onAddPage,
    required this.onSave,
    this.compact = false,
    super.key,
  });

  final ScanSession session;
  final ScanNamer names;
  final VoidCallback onAddPage;
  final VoidCallback onSave;

  /// Narrow layout: rotate and B&W share a row, buttons side by side.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rotate = SoftButton(
      icon: TablerIcons.rotate_clockwise,
      label: l10n.scanRotate,
      onTap: session.rotateSelected,
      height: 40,
      radius: 12,
      fontSize: 12.5,
      horizontal: 12,
    );
    final bw = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.scanBlackAndWhite, style: _body),
        const SizedBox(width: 10),
        EncoreSwitch(
          value: session.blackAndWhite,
          onTap: session.toggleBlackAndWhite,
        ),
      ],
    );
    final save = AmberButton(
      icon: TablerIcons.device_floppy,
      label: l10n.scanSavePdf,
      onTap: session.count == 0 ? null : onSave,
      height: 44,
      radius: 14,
      expand: !compact,
    );
    final add = SoftButton(
      icon: TablerIcons.camera_plus,
      label: l10n.scanAddPage,
      onTap: onAddPage,
      height: 44,
      radius: 14,
    );
    final name = _field(l10n.scanName, names.name, session.rename);
    final composer = _field(
      l10n.browseFieldComposer,
      names.composer,
      session.setComposer,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        if (compact)
          Row(
            spacing: 10,
            children: [
              Expanded(flex: 3, child: name),
              Expanded(flex: 2, child: composer),
            ],
          )
        else ...[
          name,
          composer,
        ],
        if (compact)
          Row(children: [rotate, const Spacer(), bw])
        else ...[
          Align(alignment: AlignmentDirectional.centerStart, child: rotate),
          bw,
        ],
        _contrast(l10n),
        if (compact)
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 10,
            children: [add, save],
          )
        else ...[
          const SizedBox(height: 4),
          add,
          save,
        ],
      ],
    );
  }

  Widget _field(
    String label,
    TextEditingController text,
    ValueChanged<String> onChanged,
  ) => TextField(
    controller: text,
    onChanged: onChanged,
    style: EncoreText.sans(size: TextSize.body, weight: FontWeight.w500),
    cursorColor: EncoreColors.amber,
    decoration: InputDecoration(
      isDense: true,
      labelText: label,
      labelStyle: EncoreText.sans(
        size: TextSize.footnote,
        color: EncoreColors.textMuted,
      ),
      filled: true,
      fillColor: EncoreColors.fill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    ),
  );

  TextStyle get _body => EncoreText.sans(
    size: TextSize.callout,
    weight: FontWeight.w500,
    color: Colors.white,
  );

  Widget _contrast(AppLocalizations l10n) => Row(
    children: [
      AppIcon(
        TablerIcons.contrast,
        size: 15,
        color: EncoreColors.textSecondary,
      ),
      const SizedBox(width: 8),
      Text(l10n.scanContrast, style: _body),
      Expanded(
        child: SliderTheme(
          data: SliderThemeData(
            trackHeight: 4,
            activeTrackColor: EncoreColors.amber,
            inactiveTrackColor: EncoreColors.fillStrong,
            thumbColor: Colors.white,
            overlayColor: EncoreColors.amber.withValues(alpha: 0.15),
          ),
          child: Slider(
            value: session.contrast,
            min: 0.5,
            max: 2,
            onChanged: session.setContrast,
          ),
        ),
      ),
      SizedBox(
        width: 40,
        child: Text(
          NumberFormat.percentPattern(l10n.localeName).format(session.contrast),
          textAlign: TextAlign.end,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textTertiary,
          ),
        ),
      ),
    ],
  );
}
