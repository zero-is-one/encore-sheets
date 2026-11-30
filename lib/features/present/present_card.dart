import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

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
    final muted = EncoreText.sans(size: 12.5, color: EncoreColors.white(0.55));
    return ListenableBuilder(
      listenable: _p,
      builder: (context, _) {
        final chosen = _chosen;
        return ReaderDialog(
          eyebrow: 'THIS SCORE',
          title: 'Present',
          width: 460,
          onClose: widget.onClose,
          children: [
            const SizedBox(height: 10),
            Text(_intro(), style: muted),
            const SizedBox(height: 16),
            Text(
              'DISPLAY',
              style: EncoreText.label(color: EncoreColors.white(0.45)),
            ),
            const SizedBox(height: 8),
            for (final d in _p.displays) _display(d, chosen),
            const SizedBox(height: 16),
            Text(
              'SHOW',
              style: EncoreText.label(color: EncoreColors.white(0.45)),
            ),
            const SizedBox(height: 8),
            if (chosen.screen != null)
              Text(
                'Just the music, full screen on ${chosen.name}. This screen '
                'keeps its controls and markings, and the page follows your '
                'turns.',
                style: muted,
              )
            else ...[
              ReaderSegmented(
                height: 40,
                options: const [
                  (TablerIcons.file_music, 'Clean page'),
                  (TablerIcons.devices, 'Mirror'),
                ],
                selected: _p.clean ? 0 : 1,
                onSelect: (i) => _p.setClean(i == 0),
              ),
              const SizedBox(height: 6),
              Text(
                _p.clean
                    ? 'Just the music: no markings, toolbar or pop-ups.'
                    : 'Exactly what this screen shows, markings and controls '
                          'included.',
                style: muted,
              ),
            ],
            const SizedBox(height: 20),
            if (_p.on)
              SoftButton(
                icon: TablerIcons.player_stop,
                label: 'Stop presenting',
                height: 44,
                radius: 12,
                onTap: () {
                  _p.stop();
                  widget.onToast?.call('Stopped presenting');
                },
              )
            else
              AmberButton(
                icon: TablerIcons.cast,
                label: 'Present on ${chosen.name}',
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
    widget.onClose();
    await _p.start(d);
    toast?.call(
      _p.display == d
          ? 'Presenting on ${d.name}'
          : "Couldn't show the score on ${d.name}",
    );
  }

  /// What presenting does here:a second screen when one is connected,
  /// else the system's mirroring (or, on a computer, the other screen).
  String _intro() {
    if (_p.screens.isNotEmpty) {
      return 'Show the score on a TV or projector, for a lesson or a '
          'rehearsal: a second screen is connected, so it can show the '
          'page by itself while you keep reading here.';
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.macOS || TargetPlatform.windows || TargetPlatform.linux =>
        'Show the score on a TV or projector: mirror your desktop to it, '
            'or extend the desktop and drag this window onto it, then '
            'present here.',
      TargetPlatform.android =>
        'Show the score on a TV or projector, for a lesson or a rehearsal: '
            'connect it with a cable or Cast screen and it shows up here as '
            "a second screen. Or start your device's screen mirroring, then "
            'present here.',
      _ =>
        'Show the score on a TV or projector, for a lesson or a '
            "rehearsal: start your device's screen mirroring (AirPlay, "
            'Cast, Smart View or a cable), then present here.',
    };
  }

  Widget _display(PresentDisplay d, PresentDisplay chosen) {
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
              Expanded(child: Text(d.name, style: EncoreText.sans(size: 14))),
              Text(
                live ? 'Presenting' : d.via,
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
