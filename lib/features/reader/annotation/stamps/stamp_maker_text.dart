import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/theme/ink_colors.dart';
import '../toolbar_parts.dart';
import 'stamp_draft.dart';
import 'stamp_maker_parts.dart';
import 'stamps.dart';

/// Font size of the words on the Text tab's paper, before shrinking to
/// fit.
const _editSize = 40.0;

/// The stamp maker's Text tab paper: the words typed straight onto it,
/// shown as the stamp they make (font and frame), shrunk to fit.
class StampTextPaper extends StatefulWidget {
  const StampTextPaper({required this.draft, super.key});

  final StampDraft draft;

  @override
  State<StampTextPaper> createState() => _StampTextPaperState();
}

class _StampTextPaperState extends State<StampTextPaper> {
  late final _text = TextEditingController(text: widget.draft.text);

  @override
  void didUpdateWidget(StampTextPaper old) {
    super.didUpdateWidget(old);
    // Revert puts back the text the maker opened with.
    if (widget.draft.text != _text.text) _text.text = widget.draft.text;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    return StampPaper(
      child: LayoutBuilder(
        builder: (context, box) {
          final id = d.styled.id;
          final e = d.text.trim().isEmpty ? null : stampExtent(id, _editSize);
          final fit = e == null
              ? 1.0
              : [
                  1.0,
                  (box.maxWidth - 32) / e.width,
                  (box.maxHeight - 24) / e.height,
                ].reduce((a, b) => a < b ? a : b);
          final size = _editSize * fit;
          return Stack(
            alignment: Alignment.center,
            children: [
              if (e != null)
                Positioned.fill(child: StampIdPreview(id: id, size: size)),
              // The stamp is painted underneath; the field over it shows
              // only the cursor and selection.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _text,
                  autofocus: d.text.isEmpty,
                  textAlign: TextAlign.center,
                  onChanged: (t) => d.set(() => d.text = t),
                  cursorColor: InkColors.black,
                  style: styledTextStyle(d.font, size, Colors.transparent),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    hintText: context.l10n.annotationStampTextHint,
                    hintStyle: EncoreText.sans(
                      size: TextSize.callout,
                      color: EncoreColors.shadow,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The Text tab's tools, in one row under the paper: the fonts, each in
/// its own lettering, and the frames as small shapes.
class StampTextTools extends StatelessWidget {
  const StampTextTools({required this.draft, super.key});

  final StampDraft draft;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = draft;
    final frames = [
      (TextFrame.none, TablerIcons.letter_a, l10n.annotationStampFrameNone),
      (TextFrame.box, TablerIcons.square, l10n.annotationStampFrameBox),
      (
        TextFrame.rounded,
        TablerIcons.square_rounded,
        l10n.annotationStampFrameRounded,
      ),
      (TextFrame.circle, TablerIcons.circle, l10n.annotationStampFrameCircle),
    ];
    return MakerToolRow(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: MakerChoices(
            options: [
              (StampFont.serif, l10n.annotationStampFontSerif),
              (StampFont.sans, l10n.annotationStampFontSans),
              (StampFont.hand, l10n.annotationStampFontHand),
            ],
            selected: d.font,
            onSelect: (f) => d.set(() => d.font = f),
            styleOf: (f, c) => styledTextStyle(f, 14, c).copyWith(height: 1),
          ),
        ),
        const MakerToolGap(),
        for (final (frame, icon, name) in frames)
          ToolbarButton(
            icon: icon,
            tooltip: '${l10n.annotationStampFrame}: $name',
            selected: d.frame == frame,
            onTap: () => d.set(() => d.frame = frame),
          ),
      ],
    );
  }
}
