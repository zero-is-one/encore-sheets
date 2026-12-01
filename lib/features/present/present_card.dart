import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_widgets.dart';
import '../reader/widgets/reader_dialogs.dart';
import '../reader/widgets/reader_segmented.dart';
import 'presenter.dart';

/// Tools › This score › Present: pick a display and start; while
/// presenting, the same card stops it. A second screen (HDMI, USB-C, cast)
/// gets a clean full-screen page while this screen keeps its reader; the
/// mirrored screen can show a clean page (the music only) or mirror this
/// screen exactly.
class PresentCard extends StatefulWidget {
  const PresentCard({required this.onClose, this.onToast, super.key});

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  @override
  State<PresentCard> createState() => _PresentCardState();
}

class _PresentCardState extends State<PresentCard> {
  final _p = Presenter.shared;

  /// The display tapped here, if any (else the first one offered).
  PresentDisplay? _tapped;

  PresentDisplay get _chosen {
    final all = _p.displays;
    return _p.display ?? (all.contains(_tapped) ? _tapped! : all.first);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = EncoreText.sans(size: 12.5, color: EncoreColors.white(0.55));
    return ListenableBuilder(
      listenable: _p,
      builder: (context, _) {
        final chosen = _chosen;
        final chosenName = chosen.label(l10n);
        return ReaderDialog(
          eyebrow: l10n.presentEyebrow,
          title: l10n.presentTitle,
          width: 460,
          onClose: widget.onClose,
          children: [
            const SizedBox(height: 10),
            Text(_intro(l10n), style: muted),
            const SizedBox(height: 16),
            Text(
              l10n.presentDisplayHeading,
              style: EncoreText.label(color: EncoreColors.white(0.45)),
            ),
            const SizedBox(height: 8),
            for (final d in _p.displays) _display(l10n, d, chosen),
            const SizedBox(height: 16),
            Text(
              l10n.presentShowHeading,
              style: EncoreText.label(color: EncoreColors.white(0.45)),
            ),
            const SizedBox(height: 8),
            if (chosen.screen != null)
              Text(l10n.presentShowSecondScreen(chosenName), style: muted)
            else ...[
              ReaderSegmented(
                height: 40,
                options: [
                  (TablerIcons.file_music, l10n.presentCleanPage),
                  (TablerIcons.devices, l10n.presentMirror),
                ],
                selected: _p.clean ? 0 : 1,
                onSelect: (i) => _p.setClean(i == 0),
              ),
              const SizedBox(height: 6),
              Text(
                _p.clean
                    ? l10n.presentCleanPageDescription
                    : l10n.presentMirrorDescription,
                style: muted,
              ),
            ],
            const SizedBox(height: 20),
            if (_p.on)
              SoftButton(
                icon: TablerIcons.player_stop,
                label: l10n.presentStop,
                height: 44,
                radius: 12,
                onTap: () {
                  _p.stop();
                  widget.onToast?.call(l10n.presentStopped);
                },
              )
            else
              AmberButton(
                icon: TablerIcons.cast,
                label: l10n.presentOn(chosenName),
                height: 44,
                radius: 12,
                expand: true,
                onTap: () => unawaited(_start(chosen)),
              ),
          ],
        );
      },
    );
  }

  Future<void> _start(PresentDisplay d) async {
    final toast = widget.onToast;
    final l10n = context.l10n;
    final name = d.label(l10n);
    widget.onClose();
    await _p.start(d);
    toast?.call(
      _p.display == d ? l10n.presentStarted(name) : l10n.presentFailed(name),
    );
  }

  /// What presenting does here:a second screen when one is connected,
  /// else the system's mirroring (or, on a computer, the other screen).
  String _intro(AppLocalizations l10n) {
    if (_p.screens.isNotEmpty) return l10n.presentIntroSecondScreen;
    return switch (defaultTargetPlatform) {
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => l10n.presentIntroDesktop,
      TargetPlatform.android => l10n.presentIntroAndroid,
      _ => l10n.presentIntroMirroring,
    };
  }

  Widget _display(
    AppLocalizations l10n,
    PresentDisplay d,
    PresentDisplay chosen,
  ) {
    final selected = chosen == d;
    final live = _p.display == d;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Tap(
        onTap: _p.on ? null : () => setState(() => _tapped = d),
        radius: 12,
        color: selected
            ? EncoreColors.amber.withValues(alpha: 0.1)
            : EncoreColors.white(0.05),
        border: Border.all(
          color: selected ? EncoreColors.amber : Colors.transparent,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              AppIcon(d.icon, size: 16, color: EncoreColors.white(0.8)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(d.label(l10n), style: EncoreText.sans(size: 14)),
              ),
              Text(
                live ? l10n.presentPresenting : d.via(l10n),
                style: EncoreText.sans(
                  size: 12,
                  weight: live ? FontWeight.w600 : FontWeight.w400,
                  color: live ? EncoreColors.amber : EncoreColors.white(0.45),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
