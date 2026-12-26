import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/settings_rows.dart';
import '../../share/widgets/text_segmented.dart';
import '../backup_nav.dart';
import '../places/backup_places.dart';
import '../places/backup_texts.dart';
import '../places/checkpoints.dart';
import '../widgets/backup_rows.dart';
import '../widgets/library_status.dart';
import 'place_page.dart';

/// Schedule: whether changes are saved by themselves or only when the user
/// asks, and whether older copies are kept too, how far apart and how many.
class SchedulePage extends StatelessWidget {
  const SchedulePage({required this.id, super.key});

  final String id;

  void _change(void Function(BackupPlace p) f) =>
      BackupPlaces.shared.change(id, f, contents: false);

  @override
  Widget build(BuildContext context) => PlaceBuilder(
    id: id,
    builder: (context, place) {
      final l10n = context.l10n;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsGroup(
            title: l10n.backupWhen,
            rows: [
              BackupRow(
                icon: TablerIcons.refresh,
                label: l10n.backupAutomatically,
                note: l10n.backupAutomaticallyNote,
                chosen: !place.manual,
                onTap: () => _change((p) => p.manual = false),
              ),
              BackupRow(
                icon: TablerIcons.cloud_upload,
                label: l10n.backupManually,
                note: l10n.backupManuallyNote,
                chosen: place.manual,
                onTap: () => _change((p) => p.manual = true),
              ),
            ],
          ),
          if (place.manual)
            BackupText(
              l10n.backupManualWarning,
              color: EncoreColors.attention,
              top: 10,
            ),
          SettingsGroup(
            title: l10n.backupCheckpoints,
            rows: [
              BackupRow(
                icon: TablerIcons.history,
                label: l10n.backupOlder,
                note: l10n.backupOlderNote,
                toggle: place.older,
                onTap: () => _change((p) => p.older = !p.older),
              ),
              if (place.older) ...[
                if (!place.manual) _every(l10n, place),
                BackupRow(
                  label: l10n.backupHowMany,
                  note: l10n.backupHowManyNote,
                  trailing: _Stepper(
                    value: place.keep,
                    onChange: (n) => _change((p) => p.keep = n),
                  ),
                ),
              ],
            ],
          ),
          BackupText(
            place.older
                ? placeReach(l10n, place)
                : place.manual
                ? l10n.backupLatestOnlyManual
                : l10n.backupLatestOnlyNote,
            color: place.older ? EncoreColors.textPrimary : null,
          ),
        ],
      );
    },
  );

  Widget _every(AppLocalizations l10n, BackupPlace place) => Padding(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(l10n.backupOneEvery, style: EncoreText.sans(size: TextSize.body)),
        TextSegmented(
          options: [
            l10n.backupEveryDay,
            l10n.backupEveryWeek,
            l10n.backupEveryTwoWeeks,
            l10n.backupEveryMonth,
          ],
          selected: place.every.index,
          onSelect: (i) => _change((p) => p.every = CheckpointEvery.values[i]),
        ),
      ],
    ),
  );
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.onChange});

  final int value;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget step(IconData icon, String label, int to) {
      final can = to >= 1 && to <= BackupPlace.maxKeep;
      return Opacity(
        opacity: can ? 1 : 0.35,
        child: SizedBox(
          width: 44,
          height: 36,
          child: Tap(
            onTap: can ? () => onChange(to) : null,
            semanticLabel: label,
            radius: 10,
            color: EncoreColors.fillRaised,
            child: Center(child: AppIcon(icon, size: 14)),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        step(TablerIcons.minus, l10n.backupKeepFewer, value - 1),
        SizedBox(
          width: 40,
          child: Text(
            '$value',
            key: const ValueKey('keep-count'),
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.body,
              weight: FontWeight.w500,
            ),
          ),
        ),
        step(TablerIcons.plus, l10n.backupKeepMore, value + 1),
      ],
    );
  }
}

/// The switches for what goes in besides the library itself. The handlers
/// are null while nothing can be changed.
List<Widget> contentsRows(
  AppLocalizations l10n, {
  required bool audio,
  required bool settings,
  required bool bindings,
  required int? audioBytes,
  required VoidCallback? onAudio,
  required VoidCallback? onSettings,
  required VoidCallback? onBindings,
}) => [
  BackupRow(
    icon: TablerIcons.microphone,
    label: l10n.cloudBackupSound,
    note: librarySize(l10n, audioBytes),
    toggle: audio,
    onTap: onAudio,
  ),
  BackupRow(
    icon: TablerIcons.settings,
    label: l10n.backupIncludeAppSettings,
    toggle: settings,
    onTap: onSettings,
  ),
  BackupRow(
    icon: TablerIcons.keyboard,
    label: l10n.backupIncludeBindings,
    toggle: bindings,
    onTap: onBindings,
  ),
];

/// What goes in: what the backups in one place hold.
class ContentsPage extends StatelessWidget {
  const ContentsPage({required this.nav, required this.id, super.key});

  final BackupNav nav;
  final String id;

  void _change(void Function(BackupPlace p) f) =>
      BackupPlaces.shared.change(id, f);

  @override
  Widget build(BuildContext context) => PlaceBuilder(
    id: id,
    builder: (context, place) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BackupText(context.l10n.backupAlwaysIn),
        BackupBox(
          rows: contentsRows(
            context.l10n,
            audio: place.audio,
            settings: place.settings,
            bindings: place.bindings,
            audioBytes: nav.audioBytes,
            onAudio: () => _change((p) => p.audio = !p.audio),
            onSettings: () => _change((p) => p.settings = !p.settings),
            onBindings: () => _change((p) => p.bindings = !p.bindings),
          ),
        ),
      ],
    ),
  );
}

/// Asks before a place is removed, and says what's left without it.
class RemovePlacePage extends StatelessWidget {
  const RemovePlacePage({required this.nav, required this.id, super.key});

  final BackupNav nav;
  final String id;

  void _remove() {
    BackupPlaces.shared.remove(id);
    nav.home();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final others = [
      for (final p in BackupPlaces.shared.places)
        if (p.id != id) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BackupText(l10n.backupRemoveBody),
        if (!others.any((p) => p.away))
          BackupText(
            others.isEmpty ? l10n.backupRemoveNone : l10n.backupRemoveOnlyHere,
            color: EncoreColors.attention,
          ),
        BackupButtons([
          softButton(l10n.commonCancel, nav.pop),
          roseButton(l10n.commonRemove, _remove),
        ]),
      ],
    );
  }
}
