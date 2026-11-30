import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_widgets.dart';
import '../reader/widgets/reader_dialogs.dart';
import '../reader/widgets/reader_segmented.dart';
import 'presenter.dart';

/// Tools › This score › Present: pick a display, choose Clean page (the
/// music only: no markings or controls) or Mirror (exactly this screen),
/// and start; while presenting, the same card stops it.
class PresentCard extends StatefulWidget {
  const PresentCard({required this.onClose, this.onToast, super.key});

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  @override
  State<PresentCard> createState() => _PresentCardState();
}

class _PresentCardState extends State<PresentCard> {
  final _p = Presenter.shared;
  late PresentDisplay _chosen = _p.display ?? presentDisplays.first;

  @override
  Widget build(BuildContext context) {
    final muted = EncoreText.sans(size: 12.5, color: EncoreColors.white(0.55));
    return ListenableBuilder(
      listenable: _p,
      builder: (context, _) => ReaderDialog(
        eyebrow: 'THIS SCORE',
        title: 'Present',
        width: 460,
        onClose: widget.onClose,
        children: [
          const SizedBox(height: 10),
          Text(
            'Show the score on a TV or projector, for a lesson or a '
            "rehearsal: start your device's screen mirroring (AirPlay, Cast, "
            'Smart View or a cable), then present here.',
            style: muted,
          ),
          const SizedBox(height: 16),
          Text(
            'DISPLAY',
            style: EncoreText.label(color: EncoreColors.white(0.45)),
          ),
          const SizedBox(height: 8),
          for (final d in presentDisplays) _display(d),
          const SizedBox(height: 16),
          Text(
            'SHOW',
            style: EncoreText.label(color: EncoreColors.white(0.45)),
          ),
          const SizedBox(height: 8),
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
              label: 'Present on ${_chosen.name}',
              height: 44,
              radius: 12,
              expand: true,
              onTap: () {
                _p.start(_chosen);
                widget.onToast?.call('Presenting on ${_chosen.name}');
                widget.onClose();
              },
            ),
        ],
      ),
    );
  }

  Widget _display(PresentDisplay d) {
    final selected = (_p.display ?? _chosen) == d;
    final live = _p.display == d;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Tap(
        onTap: _p.on ? null : () => setState(() => _chosen = d),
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
