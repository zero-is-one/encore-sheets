import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import 'reflow_search_status.dart';
import 'reflow_zoom_card.dart';
import 'toolbar_button.dart';

/// The reader's top bar in Reflow: Exit and Edit (the zone editor) at the
/// left, the score's [title] in the middle, and Zoom (a card with a slider
/// under the bar) at the right. While the
/// systems are being found ([search]) a line under the title counts the
/// pages and an amber line fills along the bottom.
class ReflowBar extends StatefulWidget {
  const ReflowBar({
    required this.title,
    required this.zoom,
    required this.onExit,
    required this.onEdit,
    required this.onZoom,
    required this.search,
    super.key,
  });

  /// Its height, without the safe area above it.
  static const height = 56.0;

  final String title;

  /// The search for systems on the score's pages: its progress shows under
  /// the title and as a line along the bar's bottom edge.
  final ValueListenable<ZoneSearch?> search;
  final double zoom;
  final VoidCallback onExit;
  final VoidCallback onEdit;
  final ValueChanged<double> onZoom;

  @override
  State<ReflowBar> createState() => _ReflowBarState();
}

class _ReflowBarState extends State<ReflowBar> {
  bool _zooming = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _bar(context),
        if (_zooming)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 6, end: 12),
            child: ReflowZoomCard(
              zoom: widget.zoom,
              onZoom: widget.onZoom,
              label: l10n.reflowZoom,
            ),
          ),
      ],
    );
  }

  Widget _bar(BuildContext context) => ReflowSearchBuilder(
    search: widget.search,
    builder: (context, search, ready) => Stack(
      children: [
        _row(context, search, ready),
        PositionedDirectional(
          start: 0,
          end: 0,
          bottom: 0,
          child: ReflowSearchLine(search: search),
        ),
      ],
    ),
  );

  Widget _row(BuildContext context, ZoneSearch? search, bool ready) {
    final l10n = context.l10n;
    // A near-solid fill and no backdrop blur: a blur reruns every frame the
    // strip scrolls under the bar.
    return ClipRect(
      child: RepaintBoundary(
        child: Container(
          decoration: BoxDecoration(
            color: EncoreColors.ink.withValues(alpha: 0.96),
            border: Border(bottom: BorderSide(color: EncoreColors.border)),
          ),
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: ReflowBar.height,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: LayoutBuilder(
                  builder: (context, box) {
                    // Narrow windows: icons only, and no title.
                    final wide = box.maxWidth >= 560;
                    return Row(
                      spacing: 8,
                      children: [
                        ToolbarButton(
                          icon: TablerIcons.x,
                          tooltip: l10n.reflowExit,
                          onTap: widget.onExit,
                        ),
                        ToolbarButton(
                          icon: TablerIcons.pencil,
                          tooltip: l10n.reflowEditZonesTitle,
                          label: wide ? l10n.commonEdit : null,
                          // Bare, like Annotate in the top bar.
                          kind: ToolbarKind.action,
                          onTap: widget.onEdit,
                        ),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (wide)
                                Text(
                                  widget.title,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: EncoreText.sans(
                                    size: TextSize.body,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              // Narrow windows too, in the title's place.
                              if (search != null || ready)
                                ReflowSearchLabel(search: search, ready: ready),
                            ],
                          ),
                        ),
                        ToolbarButton(
                          icon: TablerIcons.zoom_in,
                          tooltip: l10n.reflowZoom,
                          label: l10n.reflowZoomValue(widget.zoom),
                          active: _zooming,
                          onTap: () => setState(() => _zooming = !_zooming),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
