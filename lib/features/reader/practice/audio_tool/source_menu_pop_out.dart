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
import 'audio_rows.dart';
import 'pop_out.dart';
import 'remove_with_undo.dart';

/// The menu of one of the score's audio: Rename, Save to audio library, Use with other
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
            detail: inLibrary
                ? l10n.audioRemoveKeeps
                : l10n.audioDeletesRecording,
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
                          TickBox(on: on.contains(s.id)),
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
