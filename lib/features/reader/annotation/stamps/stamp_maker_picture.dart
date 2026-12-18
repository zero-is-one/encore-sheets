import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/app_work.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/theme/ink_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'stamp_draft.dart';
import 'stamp_image_prep.dart';
import 'stamp_maker_parts.dart';

/// The stamp maker's Picture tab: a photo or image file, with its paper
/// removed, either as ink only (drawn in the stamp colour) or keeping
/// its colours.
class StampPicturePane extends StatefulWidget {
  const StampPicturePane({required this.draft, super.key});

  final StampDraft draft;

  @override
  State<StampPicturePane> createState() => _StampPicturePaneState();
}

class _StampPicturePaneState extends State<StampPicturePane> {
  final _picker = ImagePicker();
  bool _failed = false;

  StampDraft get _d => widget.draft;

  Future<void> _pick(ImageSource source) async {
    final file = await AppWork.during(
      () => _picker.pickImage(source: source, maxWidth: 2000),
    );
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    _d.set(() => _d.source = bytes);
    await _prepare();
  }

  Future<void> _prepare() async {
    final bytes = _d.source;
    if (bytes == null) return;
    _d.set(() => _d.preparing = true);
    final made = await prepareStampImage(bytes, inkOnly: _d.inkOnly);
    if (!mounted) return;
    setState(() => _failed = made == null);
    _d.set(() {
      _d.picture = made;
      _d.preparing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final picture = _d.picture;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        StampPaper(
          height: 130,
          child: _d.preparing
              ? const Center(
                  child: SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : picture != null
              ? Padding(
                  padding: const EdgeInsets.all(10),
                  child: Image.memory(
                    picture.png,
                    color: _d.inkOnly ? InkColors.black : null,
                    colorBlendMode: BlendMode.srcIn,
                    gaplessPlayback: true,
                  ),
                )
              : Center(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      _failed
                          ? l10n.annotationStampPictureFailed
                          : l10n.annotationStampPictureHint,
                      textAlign: TextAlign.center,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: EncoreColors.scrim,
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            SoftButton(
              icon: TablerIcons.photo,
              label: l10n.annotationStampPickPicture,
              height: 34,
              radius: 10,
              fontSize: 12.5,
              horizontal: 12,
              onTap: () => unawaited(_pick(ImageSource.gallery)),
            ),
            if (_picker.supportsImageSource(ImageSource.camera))
              SoftButton(
                icon: TablerIcons.camera,
                label: l10n.annotationStampTakePhoto,
                height: 34,
                radius: 10,
                fontSize: 12.5,
                horizontal: 12,
                onTap: () => unawaited(_pick(ImageSource.camera)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        MakerChoices(
          options: [
            (true, l10n.annotationStampInkOnly),
            (false, l10n.annotationStampKeepColours),
          ],
          selected: _d.inkOnly,
          onSelect: (v) {
            if (v == _d.inkOnly) return;
            _d.set(() => _d.inkOnly = v);
            unawaited(_prepare());
          },
        ),
        if (_d.inkOnly)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              l10n.annotationStampColourHint,
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
      ],
    );
  }
}
