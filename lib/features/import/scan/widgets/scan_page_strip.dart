import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../scan_models.dart';
import 'scan_photo.dart';

/// Captured pages in a row: tap to review one, long-press and drag onto
/// another to reorder, × to remove. Ends with an "Add page" tile.
class ScanPageStrip extends StatelessWidget {
  const ScanPageStrip({
    required this.session,
    required this.page,
    required this.onAdd,
    this.height = 132,
    super.key,
  });

  final ScanSession session;
  final ScanPageBuilder page;
  final VoidCallback onAdd;
  final double height;

  @override
  Widget build(BuildContext context) {
    final pages = session.pages;
    final thumbH = height - 40;
    final thumbW = thumbH * scanPageAspect;
    final add = context.l10n.commonAdd;
    // The scanned pages are the new score's order: left to right in every
    // language.
    return SizedBox(
      height: height,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: _strip(pages, thumbW, thumbH, add),
      ),
    );
  }

  Widget _strip(
    List<ScanPage> pages,
    double thumbW,
    double thumbH,
    String add,
  ) => ListView.separated(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    itemCount: pages.length + 1,
    separatorBuilder: (_, _) => const SizedBox(width: 12),
    itemBuilder: (context, i) {
      if (i == pages.length) {
        return SizedBox(
          width: thumbW,
          child: Column(
            children: [
              SizedBox(
                height: thumbH,
                child: DashedBox(
                  radius: 6,
                  child: Tap(
                    onTap: onAdd,
                    radius: 6,
                    child: Center(
                      child: AppIcon(
                        TablerIcons.camera_plus,
                        size: 18,
                        color: EncoreColors.white(0.55),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(add, style: _label(false)),
            ],
          ),
        );
      }
      final p = pages[i];
      final thumb = _thumb(context, p, i, thumbW, thumbH);
      return DragTarget<int>(
        onWillAcceptWithDetails: (d) => d.data != p.id,
        onAcceptWithDetails: (d) => session.move(d.data, i),
        builder: (context, candidates, _) => LongPressDraggable<int>(
          data: p.id,
          delay: const Duration(milliseconds: 250),
          feedback: Opacity(
            opacity: 0.85,
            child: SizedBox(
              width: thumbW,
              height: thumbH,
              child: _image(context, p),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.3, child: thumb),
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: candidates.isNotEmpty
                      ? EncoreColors.amber
                      : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            child: thumb,
          ),
        ),
      );
    },
  );

  TextStyle _label(bool on) => EncoreText.sans(
    size: 11,
    weight: FontWeight.w600,
    color: on ? EncoreColors.amber : EncoreColors.white(0.5),
  );

  Widget _image(BuildContext context, ScanPage p) => RotatedBox(
    quarterTurns: p.quarterTurns,
    child: ScanPhoto(
      page: page(context, p.sourcePage),
      real: session.real,
      inset: 5,
      filter: scanFilter(contrast: session.contrast, bw: session.blackAndWhite),
    ),
  );

  Widget _thumb(BuildContext context, ScanPage p, int i, double w, double h) {
    final on = i == session.selectedIndex;
    return GestureDetector(
      onTap: () => session.select(i),
      child: SizedBox(
        width: w,
        child: Column(
          children: [
            SizedBox(
              height: h,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: on
                              ? EncoreColors.amber
                              : EncoreColors.white(0.1),
                          width: on ? 2.5 : 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Center(child: _image(context, p)),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -8,
                    right: -8,
                    child: RoundIconButton(
                      key: ValueKey('scan-remove-${p.id}'),
                      icon: TablerIcons.x,
                      tooltip: context.l10n.commonRemove,
                      onTap: () => session.remove(p.id),
                      size: 24,
                      iconSize: 10,
                      background: EncoreColors.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text('${i + 1}', style: _label(on)),
          ],
        ),
      ),
    );
  }
}
