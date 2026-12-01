import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_document.dart';
import '../reader_models.dart';
import '../score_view/score_page.dart';
import '../widgets/reader_dialogs.dart';
import 'score_marks.dart';

/// Display › Reflow systems › Edit zones: one page with its system zones
/// outlined. Tap a zone to select it, then Split it in two or Remove it
/// (a title or footer you don't want enlarged); ‹ › moves between pages.
class ReflowZonesCard extends StatefulWidget {
  const ReflowZonesCard({
    required this.score,
    required this.marks,
    required this.page,
    required this.onClose,
    super.key,
  });

  final Score score;
  final ScoreMarks marks;

  /// 0-based page to start on.
  final int page;
  final VoidCallback onClose;

  @override
  State<ReflowZonesCard> createState() => _ReflowZonesCardState();
}

class _ReflowZonesCardState extends State<ReflowZonesCard> {
  late int _page = widget.page;
  int? _selected;

  List<Rect> get _zones => widget.marks.zonesOf(_page);

  void _edit(VoidCallback change) {
    setState(change);
    widget.marks.changed();
  }

  void _split() => _edit(() {
    final r = _zones[_selected!];
    final half = r.height / 2;
    _zones
      ..removeAt(_selected!)
      ..insertAll(_selected!, [
        Rect.fromLTWH(r.left, r.top, r.width, half),
        Rect.fromLTWH(r.left, r.top + half, r.width, half),
      ]);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ReaderDialog(
      eyebrow: l10n.reflowEyebrow,
      title: l10n.reflowEditZonesTitle,
      width: 520,
      onClose: widget.onClose,
      children: [
        const SizedBox(height: 8),
        Text(
          l10n.reflowEditZonesBody,
          style: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.55)),
        ),
        const SizedBox(height: 12),
        ScoreDocumentBuilder(
          score: widget.score,
          builder: (context, doc) =>
              doc == null ? const SizedBox(height: 300) : _pageView(doc),
        ),
        const SizedBox(height: 12),
        Row(
          spacing: 8,
          children: [
            // Page arrows: music never flips, so previous stays on the left.
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  RoundIconButton(
                    icon: TablerIcons.chevron_left,
                    size: 38,
                    background: EncoreColors.white(0.08),
                    onTap: _page == 0
                        ? null
                        : () => setState(() {
                            _page--;
                            _selected = null;
                          }),
                  ),
                  Text(
                    l10n.reflowPageNumber(_page + 1),
                    style: EncoreText.sans(size: 13),
                  ),
                  RoundIconButton(
                    icon: TablerIcons.chevron_right,
                    size: 38,
                    background: EncoreColors.white(0.08),
                    onTap: () => setState(() {
                      _page++;
                      _selected = null;
                    }),
                  ),
                ],
              ),
            ),
            const Spacer(),
            if (_selected != null) ...[
              SoftButton(
                label: l10n.reflowSplit,
                height: 38,
                radius: 10,
                fontSize: 13,
                onTap: _split,
              ),
              SoftButton(
                label: l10n.commonRemove,
                height: 38,
                radius: 10,
                fontSize: 13,
                onTap: () => _edit(() {
                  _zones.removeAt(_selected!);
                  _selected = null;
                }),
              ),
            ],
            AmberButton(
              label: l10n.commonDone,
              height: 38,
              radius: 10,
              fontSize: 13,
              onTap: widget.onClose,
            ),
          ],
        ),
      ],
    );
  }

  Widget _pageView(PdfDocument doc) {
    _page = _page.clamp(0, doc.pages.length - 1);
    return Center(
      child: SizedBox(
        height: 360,
        child: ScorePage(
          document: doc,
          pageNumber: _page + 1,
          paper: Paper.white,
          overlay: LayoutBuilder(
            builder: (context, box) {
              final s = box.biggest;
              return Stack(
                children: [
                  for (final (i, r) in _zones.indexed)
                    Positioned(
                      left: r.left * s.width,
                      top: r.top * s.height,
                      width: r.width * s.width,
                      height: r.height * s.height,
                      child: GestureDetector(
                        onTap: () => setState(() => _selected = i),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: EncoreColors.amber.withValues(
                              alpha: i == _selected ? 0.22 : 0.06,
                            ),
                            border: Border.all(
                              color: EncoreColors.amber,
                              width: i == _selected ? 2.5 : 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
