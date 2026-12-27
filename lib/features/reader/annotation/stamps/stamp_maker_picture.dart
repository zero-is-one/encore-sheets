import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/app_work.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/theme/ink_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../report/problem_messages.dart';
import '../toolbar_parts.dart';
import 'stamp_draft.dart';
import 'stamp_image_prep.dart';
import 'stamp_maker_parts.dart';

final _picker = ImagePicker();

/// The latest preparing of each draft's picture: an older one finishing
/// late is dropped.
final _jobs = Expando<int>();

/// Asks for a photo or image file from [source] and prepares it. A camera
/// that was refused, or a file that can't be read, is said on [overlay].
Future<void> pickStampPicture(
  StampDraft d,
  ImageSource source,
  OverlayState? overlay,
) async {
  void failed(String where, Object e, StackTrace stack) =>
      showProblemToast(overlay, where, e, stack, (reason) => reason);
  final XFile? file;
  try {
    file = await AppWork.during(
      () => _picker.pickImage(source: source, maxWidth: 2000),
    );
  } on PlatformException catch (e, stack) {
    return failed('getting a picture for a stamp', e, stack);
  }
  if (file == null) return;
  final Uint8List bytes;
  try {
    bytes = await file.readAsBytes();
  } on Exception catch (e, stack) {
    return failed('reading a picture for a stamp', e, stack);
  }
  d.set(() {
    d.source = bytes;
    d.turns = 0;
  });
  await prepareStampPicture(d);
}

/// Prepares the chosen picture again, with the draft's ink, paper and
/// turns.
Future<void> prepareStampPicture(StampDraft d) async {
  final bytes = d.source;
  if (bytes == null) return;
  final job = (_jobs[d] ?? 0) + 1;
  _jobs[d] = job;
  d.set(() => d.preparing = true);
  final made = await prepareStampImage(
    bytes,
    inkOnly: d.inkOnly,
    paper: d.paper,
    turns: d.turns,
  );
  // Another began, or Revert dropped the picture.
  if (_jobs[d] != job || !identical(d.source, bytes)) return;
  d.set(() {
    d.picture = made;
    d.pictureFailed = made == null;
    d.preparing = false;
  });
}

/// The stamp maker's Picture tab paper: the picture with its paper taken
/// away and trimmed to the mark, as the stamp will be. Before one is
/// chosen it says what works, and a tap chooses one.
class StampPicturePaper extends StatelessWidget {
  const StampPicturePaper({required this.draft, super.key});

  final StampDraft draft;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = draft;
    final picture = d.picture;
    if (picture == null && !d.preparing) {
      return Tap(
        onTap: () => unawaited(
          pickStampPicture(d, ImageSource.gallery, appOverlay(context)),
        ),
        radius: 12,
        child: StampPaper(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  const AppIcon(
                    TablerIcons.photo,
                    size: 28,
                    color: EncoreColors.shadow,
                  ),
                  Text(
                    d.pictureFailed
                        ? l10n.annotationStampPictureFailed
                        : l10n.annotationStampPictureHint,
                    textAlign: TextAlign.center,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.scrim,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return StampPaper(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (picture != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Image.memory(
                picture.png,
                color: d.inkOnly ? InkColors.black : null,
                colorBlendMode: BlendMode.srcIn,
                gaplessPlayback: true,
              ),
            ),
          if (d.preparing)
            const Center(
              child: SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      ),
    );
  }
}

/// The Picture tab's tools, in one row under the paper: Ink only or Keep
/// colours, how much paper to take away, Rotate, then choosing another
/// picture or taking a photo.
class StampPictureTools extends StatelessWidget {
  const StampPictureTools({required this.draft, super.key});

  final StampDraft draft;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = draft;
    final has = d.source != null;
    void redo(void Function() change) {
      d.set(change);
      unawaited(prepareStampPicture(d));
    }

    return MakerToolRow(
      children: [
        MakerEnabled(
          enabled: has,
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 2,
            runSpacing: 2,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: MakerChoices(
                  options: [
                    (true, l10n.annotationStampInkOnly),
                    (false, l10n.annotationStampKeepColours),
                  ],
                  selected: d.inkOnly,
                  onSelect: (v) {
                    if (v != d.inkOnly) redo(() => d.inkOnly = v);
                  },
                ),
              ),
              const MakerToolGap(),
              _PaperSlider(draft: d, onDone: () => redo(() {})),
              const MakerToolGap(),
              ToolbarButton(
                icon: TablerIcons.rotate_clockwise,
                tooltip: l10n.annotationStampRotate,
                onTap: () => redo(() => d.turns = (d.turns + 1) % 4),
              ),
            ],
          ),
        ),
        const MakerToolGap(),
        ToolbarButton(
          icon: TablerIcons.photo,
          tooltip: l10n.annotationStampPickPicture,
          onTap: () => unawaited(
            pickStampPicture(d, ImageSource.gallery, appOverlay(context)),
          ),
        ),
        if (_picker.supportsImageSource(ImageSource.camera))
          ToolbarButton(
            icon: TablerIcons.camera,
            tooltip: l10n.annotationStampTakePhoto,
            onTap: () => unawaited(
              pickStampPicture(d, ImageSource.camera, appOverlay(context)),
            ),
          ),
      ],
    );
  }
}

/// "Remove paper" and a short slider; the picture is prepared again when
/// the slider is let go.
class _PaperSlider extends StatelessWidget {
  const _PaperSlider({required this.draft, required this.onDone});

  final StampDraft draft;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Text(
          context.l10n.annotationStampRemovePaper,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textTertiary,
          ),
        ),
      ),
      SizedBox(
        width: 110,
        child: SliderTheme(
          data: SliderThemeData(
            activeTrackColor: EncoreColors.amber,
            thumbColor: EncoreColors.amber,
            inactiveTrackColor: EncoreColors.fillStrong,
            overlayShape: SliderComponentShape.noOverlay,
          ),
          child: Slider(
            value: draft.paper,
            onChanged: (v) => draft.set(() => draft.paper = v),
            onChangeEnd: (_) => onDone(),
          ),
        ),
      ),
    ],
  );
}
