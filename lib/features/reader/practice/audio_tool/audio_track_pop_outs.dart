import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/library/library.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../practice_tools.dart';
import 'pop_out.dart';
import 'remove_with_undo.dart';

/// A square tick box.
Widget tickBox(bool on) => Container(
  width: 20,
  height: 20,
  decoration: BoxDecoration(
    color: on ? EncoreColors.amber : Colors.transparent,
    borderRadius: BorderRadius.circular(6),
    border: Border.all(
      color: on ? EncoreColors.amber : EncoreColors.textMuted,
      width: 1.5,
    ),
  ),
  child: on
      ? const Center(
          child: AppIcon(TablerIcons.check, size: 11, color: EncoreColors.ink),
        )
      : null,
);

/// Add a track: from Files (into the library and onto this score), or
/// tick tracks already in the audio library.
class AddTrackPopOut extends StatefulWidget {
  const AddTrackPopOut({required this.tools, required this.close, super.key});

  final PracticeTools tools;
  final VoidCallback close;

  @override
  State<AddTrackPopOut> createState() => _AddTrackPopOutState();
}

class _AddTrackPopOutState extends State<AddTrackPopOut> {
  final _picked = <String>{};
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final audio = widget.tools.audio;
    final score = widget.tools.scoreId ?? 0;
    final q = _query.trim().toLowerCase();
    final items = [
      for (final a in audio.library.items)
        if (!a.scores.contains(score) &&
            (q.isEmpty || a.name.toLowerCase().contains(q)))
          a,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopOutHeader(title: l10n.audioAddTrack, onDone: widget.close),
        Tap(
          onTap: () {
            widget.close();
            unawaited(
              widget.tools.addTrackFile(fileTypeLabel: l10n.trackAudioFileType),
            );
          },
          radius: 12,
          border: Border.all(color: EncoreColors.border),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                const AppIcon(
                  TablerIcons.folder_open,
                  size: 16,
                  color: EncoreColors.amber,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.audioChooseFiles,
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        l10n.audioChooseFilesDetail,
                        style: EncoreText.sans(
                          size: TextSize.caption,
                          color: EncoreColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(l10n.audioFromLibrary.toUpperCase(), style: EncoreText.label()),
        const SizedBox(height: 6),
        SizedBox(
          height: 36,
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            style: EncoreText.sans(size: TextSize.footnote),
            decoration: InputDecoration(
              isDense: true,
              hintText: l10n.audioSearch,
              prefixIcon: const Icon(TablerIcons.search, size: 15),
              filled: true,
              fillColor: EncoreColors.fill,
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              l10n.audioLibraryEmpty,
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: EncoreColors.textTertiary,
              ),
            ),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 5 * 48),
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (final a in items)
                  _libraryRow(
                    a,
                    l10n,
                    () => setState(
                      () => _picked.contains(a.id)
                          ? _picked.remove(a.id)
                          : _picked.add(a.id),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: Tap(
            onTap: _picked.isEmpty
                ? null
                : () {
                    audio.addFromLibrary([..._picked]);
                    widget.close();
                  },
            radius: 22,
            color: _picked.isEmpty
                ? EncoreColors.fillRaised
                : EncoreColors.amber,
            child: Center(
              child: Text(
                l10n.audioAddCount(_picked.length),
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: FontWeight.w600,
                  color: _picked.isEmpty
                      ? EncoreColors.textTertiary
                      : EncoreColors.ink,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _libraryRow(
    LibraryAudio a,
    AppLocalizations l10n,
    VoidCallback onTap,
  ) {
    final on = _picked.contains(a.id);
    return Tap(
      onTap: onTap,
      radius: 8,
      color: on
          ? EncoreColors.amber.withValues(alpha: 0.08)
          : Colors.transparent,
      child: SizedBox(
        height: 48,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              tickBox(on),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(size: TextSize.footnote),
                    ),
                    Text(
                      l10n.audioOnScores(a.scores.length),
                      style: EncoreText.sans(
                        size: TextSize.caption,
                        color: EncoreColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                formatDuration(a.length),
                style: EncoreText.sans(
                  size: TextSize.caption,
                  color: EncoreColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A track's or take's menu: Rename, Save to audio library, Use with other
/// scores…, Share audio file… and Remove from this score. Only Share where
/// audio isn't [audioEditable].
class SourceMenuPopOut extends StatefulWidget {
  const SourceMenuPopOut({
    required this.tools,
    required this.source,
    required this.close,
    super.key,
  });

  final PracticeTools tools;
  final AudioSource source;
  final VoidCallback close;

  @override
  State<SourceMenuPopOut> createState() => _SourceMenuPopOutState();
}

enum _View { menu, rename, scores }

class _SourceMenuPopOutState extends State<SourceMenuPopOut> {
  var _view = _View.menu;
  late final _name = TextEditingController(text: widget.source.name);
  Set<int>? _scores;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  ScoreAudio get _audio => widget.tools.audio;
  int get _here => widget.tools.scoreId ?? 0;

  @override
  Widget build(BuildContext context) => switch (_view) {
    _View.menu => _menu(context),
    _View.rename => _rename(context),
    _View.scores => _pickScores(context),
  };

  Widget _item(
    String title, {
    String? detail,
    VoidCallback? onTap,
    Color? color,
    Widget? trailing,
  }) => Tap(
    onTap: onTap,
    radius: 8,
    child: Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: EncoreText.sans(size: TextSize.callout, color: color),
                ),
                if (detail != null)
                  Text(
                    detail,
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );

  Widget _menu(BuildContext context) {
    final l10n = context.l10n;
    final s = widget.source;
    final inLibrary = s.libraryId != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (audioEditable) ...[
          _item(
            l10n.commonRename,
            onTap: () => setState(() => _view = _View.rename),
          ),
          _item(
            inLibrary ? l10n.audioInLibrary : l10n.audioSaveToLibrary,
            detail: inLibrary
                ? l10n.audioInLibraryDetail
                : l10n.audioSaveToLibraryDetail,
            onTap: inLibrary
                ? null
                : () {
                    _audio.saveToLibrary(s);
                    widget.close();
                  },
            trailing: inLibrary
                ? const AppIcon(
                    TablerIcons.check,
                    size: 14,
                    color: EncoreColors.amber,
                  )
                : null,
          ),
          _item(
            l10n.audioUseWithOthers,
            onTap: () => setState(() => _view = _View.scores),
            trailing: AppIcon(
              TablerIcons.chevron_right,
              size: 13,
              directional: true,
              color: EncoreColors.textTertiary,
            ),
          ),
        ],
        if (s.path case final path?)
          _item(
            l10n.audioShareFile,
            onTap: () {
              widget.close();
              unawaited(
                SharePlus.instance.share(ShareParams(files: [XFile(path)])),
              );
            },
          ),
        if (audioEditable) ...[
          Divider(height: 9, color: EncoreColors.divider),
          _item(
            l10n.audioRemoveFromScore,
            detail: inLibrary ? l10n.audioRemoveKeeps : l10n.audioRemoveTake,
            color: EncoreColors.rose,
            onTap: () {
              removeWithUndo(context, _audio, s);
              widget.close();
            },
          ),
        ],
      ],
    );
  }

  Widget _rename(BuildContext context) {
    final l10n = context.l10n;
    void save() {
      _audio.rename(widget.source, _name.text);
      widget.close();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopOutHeader(title: l10n.commonRename, onDone: save),
        TextField(
          controller: _name,
          autofocus: true,
          onSubmitted: (_) => save(),
          style: EncoreText.sans(size: TextSize.callout),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: EncoreColors.fill,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }

  Widget _pickScores(BuildContext context) {
    final l10n = context.l10n;
    final id = widget.source.libraryId;
    final on = _scores ??= {
      ...?(id == null ? null : _audio.library.byId(id)?.scores),
      _here,
    };
    final scores = [...Library.shared.visibleScores]
      ..sort((a, b) {
        if (a.id == _here) return -1;
        if (b.id == _here) return 1;
        return a.title.compareTo(b.title);
      });
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopOutHeader(
          title: l10n.audioUseWithTitle,
          onDone: () {
            _audio.useWith(widget.source, on);
            widget.close();
          },
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 6 * 44),
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [
              for (final s in scores)
                Tap(
                  onTap: s.id == _here
                      ? null
                      : () => setState(
                          () => on.contains(s.id)
                              ? on.remove(s.id)
                              : on.add(s.id),
                        ),
                  radius: 8,
                  child: SizedBox(
                    height: 44,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          tickBox(on.contains(s.id)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              s.id == _here
                                  ? l10n.audioThisScore(s.title)
                                  : s.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: EncoreText.sans(size: TextSize.footnote),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.audioUseWithNote,
          style: EncoreText.sans(
            size: TextSize.caption,
            color: EncoreColors.textTertiary,
          ),
        ),
      ],
    );
  }
}
