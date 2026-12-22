import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_widgets.dart';
import '../reader/settings/pages/ask_passcode.dart';
import '../reader/settings/restrictions.dart';
import '../reader/widgets/reader_dialogs.dart';
import 'layer_choice.dart';
import 'page_choice.dart';
import 'share_export.dart';
import 'share_formats.dart';
import 'widgets/layer_ticks.dart';
import 'widgets/marked_page_preview.dart';
import 'widgets/pages_row.dart';
import 'widgets/share_option_row.dart';
import 'widgets/text_segmented.dart';

/// Share card for a score (PDF with markings, Clean PDF, Encore file) or a
/// setlist (Text list, Combined PDF, Package). A score open from a setlist
/// gets This score / Setlist tabs, so either can be shared from the reader.
/// A score's PDF can go out as just some of its pages, and with just the
/// markings on some of its layers.
/// Share builds the file and opens the system share sheet. Printing is in
/// the Tools menu.
class ShareCard extends StatefulWidget {
  const ShareCard.score({
    required Score this.score,
    required this.onClose,
    this.openPages,
    this.format,
    this.inSetlist,
    this.onToast,
    this.onFailed,
    super.key,
  }) : setlist = null;

  const ShareCard.setlist({
    required Setlist this.setlist,
    required this.onClose,
    this.onToast,
    super.key,
  }) : score = null,
       openPages = null,
       format = null,
       onFailed = null,
       inSetlist = null;

  final Score? score;
  final Setlist? setlist;

  /// The pages of [score] showing in the reader; null when it isn't open.
  final PageRange? openPages;

  /// The format selected at first (the first one when null).
  final ShareFormat? format;

  /// The setlist [score] is open from: adds tabs to share it instead.
  final Setlist? inSetlist;
  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  /// Says that sharing failed, instead of [onToast].
  final void Function(Object error, StackTrace stack)? onFailed;

  @override
  State<ShareCard> createState() => _ShareCardState();
}

class _ShareCardState extends State<ShareCard> {
  /// Sharing the setlist rather than the score (the Setlist tab).
  late bool _onSetlist = widget.score == null;

  late ShareFormat _format = widget.format ?? _formats.first;

  /// Which pages of the score to send.
  late PageChoice _pages = _allPages();

  PageChoice _allPages() =>
      PageChoice(widget.score?.pages ?? 1, open: widget.openPages);

  /// Which layers go on the PDF with markings.
  late LayerChoice? _layers = _markedLayers();

  LayerChoice? _markedLayers() => switch (widget.score) {
    final s? => LayerChoice.of(s),
    null => null,
  };

  @override
  void didUpdateWidget(ShareCard old) {
    super.didUpdateWidget(old);
    if (widget.score?.id != old.score?.id) _layers = _markedLayers();
    if (widget.score?.id != old.score?.id ||
        widget.score?.pages != old.score?.pages) {
      _pages = _allPages();
    } else if (widget.openPages != old.openPages) {
      _pages = _pages.withOpen(widget.openPages);
    }
  }

  Score? get _score => _onSetlist ? null : widget.score;

  Setlist? get _setlist =>
      _onSetlist ? widget.setlist ?? widget.inSetlist : null;

  List<ShareFormat> get _formats =>
      _onSetlist ? ShareFormat.forSetlist : ShareFormat.forScore;

  String get _title => _score?.title ?? _setlist!.name;

  void _pickTab(int i) => setState(() {
    _onSetlist = i == 1;
    _format = _formats.first;
  });

  bool _busy = false;

  Future<void> _share() async {
    if (!await askPasscode(context, LockedTool.share) || !mounted) return;
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      await shareFormat(
        _format,
        l10n: l10n,
        score: _score,
        pages: _format.takesPages ? _pages.pages : null,
        layers: _layers?.layers,
        setlist: _setlist,
      );
      if (mounted) widget.onClose();
    } on Object catch (e, stack) {
      if (widget.onFailed case final failed?) {
        failed(e, stack);
      } else {
        widget.onToast?.call(l10n.shareCouldNotShare);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ReaderDialog(
      eyebrow: _onSetlist ? l10n.shareSetlistEyebrow : l10n.shareScoreEyebrow,
      title: _title,
      width: 480,
      onClose: widget.onClose,
      children: [
        if (widget.inSetlist != null) ...[
          const SizedBox(height: 16),
          TextSegmented(
            options: [l10n.shareTargetScore, l10n.shareTargetSetlist],
            selected: _onSetlist ? 1 : 0,
            onSelect: _pickTab,
          ),
        ],
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(l10n.shareFormatHeading, style: EncoreText.label()),
        ),
        for (final f in _formats) ...[
          ShareOptionRow(
            icon: f.icon,
            title: f.title(l10n),
            description: f.description(l10n),
            selected: f == _format,
            onTap: () => setState(() => _format = f),
          ),
          if (f == _format) ..._details(l10n, f),
          const SizedBox(height: 8),
        ],
        if (_format.takesPages && _pages.count > 1) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(l10n.sharePagesHeading, style: EncoreText.label()),
          ),
          PagesRow(
            choice: _pages,
            onChanged: (c) => setState(() => _pages = c),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
        AmberButton(
          label: _busy
              ? l10n.sharePreparing
              : _format.takesPages
              ? l10n.sharePages(_pages.length)
              : l10n.shareShareButton,
          icon: TablerIcons.share,
          height: 46,
          radius: 12,
          fontSize: 14,
          expand: true,
          onTap: _busy ? null : _share,
        ),
      ],
    );
  }

  /// Extra settings shown under the selected format.
  List<Widget> _details(AppLocalizations l10n, ShareFormat f) => switch (f) {
    ShareFormat.markedPdf => [
      if (_layers case final layers? when layers.offered) ...[
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: 4),
            SizedBox(
              width: 140,
              child: ExcludeSemantics(
                child: MarkedPagePreview(
                  score: _score!,
                  pages: _pages.pages,
                  layers: layers.layers,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: LayerTicks(
                heading: l10n.shareLayersHeading,
                choice: layers,
                onChanged: (c) => setState(() => _layers = c),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
      ],
    ],
    ShareFormat.textList => [
      const SizedBox(height: 8),
      _TextPreview(text: setlistAsText(l10n, _setlist!)),
    ],
    _ => const [],
  };
}

/// A few lines of the setlist as text, in a quiet box.
class _TextPreview extends StatelessWidget {
  const _TextPreview({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: EncoreColors.night,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: EncoreColors.divider),
      ),
      child: Text(
        text,
        maxLines: 6,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.sans(
          size: TextSize.footnote,
          height: 1.6,
          color: EncoreColors.textSecondary,
        ),
      ),
    );
  }
}
