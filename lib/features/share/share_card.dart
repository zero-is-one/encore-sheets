import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/encore_widgets.dart';
import '../reader/settings/app_prefs.dart';
import '../reader/settings/settings_rows.dart';
import '../reader/widgets/reader_dialogs.dart';
import 'share_export.dart';
import 'share_formats.dart';
import 'widgets/share_option_row.dart';
import 'widgets/text_segmented.dart';

/// Share card for a score (PDF with markings, Clean PDF, Editable score)
/// or a setlist (Text list, Combined PDF, Package), with Copy link and
/// Print below. Share builds the file and opens the system share sheet.
class ShareCard extends StatefulWidget {
  const ShareCard.score({
    required Score this.score,
    required this.onClose,
    this.onToast,
    super.key,
  }) : setlist = null;

  const ShareCard.setlist({
    required Setlist this.setlist,
    required this.onClose,
    this.onToast,
    super.key,
  }) : score = null;

  final Score? score;
  final Setlist? setlist;
  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  @override
  State<ShareCard> createState() => _ShareCardState();
}

class _ShareCardState extends State<ShareCard> {
  late ShareFormat _format = _formats.first;
  int _expiry = 2;

  List<ShareFormat> get _formats =>
      widget.setlist == null ? ShareFormat.forScore : ShareFormat.forSetlist;

  String get _title => widget.score?.title ?? widget.setlist!.name;

  String get _link => widget.score != null
      ? scoreLink(widget.score!)
      : setlistLink(widget.setlist!);

  Future<void> _copyLink() async {
    final copied = context.l10n.shareLinkCopied;
    await Clipboard.setData(ClipboardData(text: _link));
    widget.onToast?.call(copied);
  }

  bool _busy = false;

  Future<void> _share() async {
    if (Restrictions.shared.locks(Restriction.importShare)) {
      return widget.onToast?.call(context.l10n.shareLockedByRestrictions);
    }
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      await shareFormat(
        _format,
        l10n: l10n,
        score: widget.score,
        setlist: widget.setlist,
        expiry: _expiry,
      );
      widget.onClose();
    } on Object {
      widget.onToast?.call(l10n.shareCouldNotShare);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _print() async {
    final l10n = context.l10n;
    try {
      await printShared(score: widget.score, setlist: widget.setlist);
    } on Object {
      widget.onToast?.call(l10n.shareCouldNotPrint);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ReaderDialog(
      eyebrow: widget.setlist == null
          ? l10n.shareScoreEyebrow
          : l10n.shareSetlistEyebrow,
      title: _title,
      width: 480,
      onClose: widget.onClose,
      children: [
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            l10n.shareFormatHeading,
            style: EncoreText.label(color: EncoreColors.white(0.45)),
          ),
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
        const SizedBox(height: 8),
        AmberButton(
          label: _busy ? l10n.sharePreparing : l10n.shareShareButton,
          icon: TablerIcons.share,
          height: 46,
          radius: 12,
          fontSize: 14,
          expand: true,
          onTap: _busy ? null : _share,
        ),
        SettingsGroup(
          title: l10n.shareMoreHeading,
          rows: [
            SettingsRow(
              icon: TablerIcons.link,
              label: l10n.shareCopyLink,
              action: l10n.commonCopy,
              onTap: _copyLink,
            ),
            SettingsRow(
              icon: TablerIcons.printer,
              label: l10n.sharePrint,
              opens: true,
              onTap: _print,
            ),
          ],
        ),
      ],
    );
  }

  /// Extra settings shown under the selected format.
  List<Widget> _details(AppLocalizations l10n, ShareFormat f) => switch (f) {
    ShareFormat.editable => [
      const SizedBox(height: 10),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          l10n.shareLinkExpires,
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.6)),
        ),
      ),
      const SizedBox(height: 6),
      TextSegmented(
        options: shareExpiries(l10n),
        selected: _expiry,
        onSelect: (i) => setState(() => _expiry = i),
      ),
      const SizedBox(height: 4),
    ],
    ShareFormat.textList => [
      const SizedBox(height: 8),
      _TextPreview(text: setlistAsText(l10n, widget.setlist!)),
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
        border: Border.all(color: EncoreColors.white(0.06)),
      ),
      child: Text(
        text,
        maxLines: 6,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.sans(
          size: 12,
          height: 1.6,
          color: EncoreColors.white(0.7),
        ),
      ),
    );
  }
}
