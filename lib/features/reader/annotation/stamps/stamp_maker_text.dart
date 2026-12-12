import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import 'stamp_draft.dart';
import 'stamp_maker_parts.dart';
import 'stamps.dart';

/// The stamp maker's Text tab: the words, their font, frame and size,
/// over a preview of the stamp.
class StampTextEditor extends StatefulWidget {
  const StampTextEditor({required this.draft, super.key});

  final StampDraft draft;

  @override
  State<StampTextEditor> createState() => _StampTextEditorState();
}

class _StampTextEditorState extends State<StampTextEditor> {
  late final _text = TextEditingController(text: widget.draft.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = widget.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        StampPaper(
          child: d.text.trim().isEmpty
              ? const SizedBox.shrink()
              : StampIdPreview(id: d.styled.id, size: d.textSize),
        ),
        const SizedBox(height: 10),
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: EncoreColors.fillRaised,
            borderRadius: BorderRadius.circular(10),
          ),
          child: TextField(
            controller: _text,
            autofocus: d.text.isEmpty,
            onChanged: (t) => d.set(() => d.text = t),
            style: EncoreText.sans(size: TextSize.body),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: l10n.annotationStampTextHint,
              hintStyle: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        ),
        MakerLabel(l10n.annotationStampFont),
        MakerChoices(
          options: [
            (StampFont.serif, l10n.annotationStampFontSerif),
            (StampFont.sans, l10n.annotationStampFontSans),
            (StampFont.hand, l10n.annotationStampFontHand),
          ],
          selected: d.font,
          onSelect: (f) => d.set(() => d.font = f),
        ),
        MakerLabel(l10n.annotationStampFrame),
        MakerChoices(
          options: [
            (TextFrame.none, l10n.annotationStampFrameNone),
            (TextFrame.box, l10n.annotationStampFrameBox),
            (TextFrame.rounded, l10n.annotationStampFrameRounded),
            (TextFrame.circle, l10n.annotationStampFrameCircle),
          ],
          selected: d.frame,
          onSelect: (f) => d.set(() => d.frame = f),
        ),
        MakerLabel(l10n.annotationStampSize),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: EncoreColors.amber,
            thumbColor: EncoreColors.amber,
            inactiveTrackColor: EncoreColors.fillStrong,
            overlayShape: SliderComponentShape.noOverlay,
          ),
          child: Slider(
            value: d.textSize,
            min: 14,
            max: 72,
            onChanged: (v) => d.set(() => d.textSize = v),
          ),
        ),
      ],
    );
  }
}
