import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../widgets/reader_segmented.dart';
import 'crop_draft.dart';
import 'crop_layout.dart';

/// The controls beside or under the page while cropping ([CropLayout]): in
/// Two pages, which page of the spread is being cropped; straighten angle,
/// scope (This page / All pages / Auto all), Reset, Cancel and Done.
class CropBar extends StatelessWidget {
  const CropBar({
    required this.draft,
    required this.shape,
    required this.pages,
    required this.onSelectPage,
    required this.onDone,
    required this.onCancel,
    super.key,
  });

  final CropDraft draft;
  final CropBarShape shape;

  /// The pages showing (0-based): one, or the two of a spread.
  final List<int> pages;
  final ValueChanged<int> onSelectPage;
  final VoidCallback onDone;

  /// Leaves without saving: the only way to (Escape and the Crop action
  /// save, as Done does).
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final side = shape == CropBarShape.side;
    final safe = MediaQuery.paddingOf(context);
    final edge = BorderSide(color: EncoreColors.border);
    return Container(
      width: side ? CropLayout.sideWidth + safe.right : null,
      padding: EdgeInsets.fromLTRB(
        16 + (side ? 0 : safe.left),
        14 + (side ? safe.top : 0),
        16 + safe.right,
        14 + safe.bottom,
      ),
      decoration: BoxDecoration(
        color: EncoreColors.ink,
        border: side ? Border(left: edge) : Border(top: edge),
      ),
      child: ListenableBuilder(
        listenable: draft,
        builder: (context, _) => switch (shape) {
          CropBarShape.side => _side(context),
          CropBarShape.row => _row(context),
          CropBarShape.twoRows => _twoRows(context),
          CropBarShape.stacked => _stacked(context),
        },
      ),
    );
  }

  /// Centered beside the page; scrolls in a very short window.
  Widget _side(BuildContext context) => Center(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          if (pages.length > 1) _pages(context),
          Column(
            children: [
              Row(
                children: [
                  _angleIcon(),
                  const SizedBox(width: 8),
                  Expanded(child: _angleLabel(context)),
                  _angleValue(context),
                ],
              ),
              _slider(),
            ],
          ),
          // One under the other: side by side the longer languages
          // don't fit.
          Column(
            spacing: 4,
            children: [
              for (final (i, label) in _scopes(context).indexed)
                _ScopeRow(
                  label: label,
                  selected: draft.scope == i,
                  onTap: () => draft.update(() => draft.scope = i),
                ),
            ],
          ),
          _actions(context),
        ],
      ),
    ),
  );

  Widget _row(BuildContext context) => Row(
    spacing: 12,
    children: [
      _reset(context),
      if (pages.length > 1) SizedBox(width: 200, child: _pages(context)),
      Expanded(child: _straighten(context)),
      SizedBox(width: 430, child: _scope(context)),
      _cancel(context),
      _done(context),
    ],
  );

  Widget _twoRows(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 10,
    children: [
      Row(
        spacing: 16,
        children: [
          if (pages.length > 1) SizedBox(width: 200, child: _pages(context)),
          Expanded(child: _straighten(context)),
        ],
      ),
      Row(
        spacing: 12,
        children: [
          _reset(context),
          Expanded(child: _scope(context)),
          _cancel(context),
          _done(context),
        ],
      ),
    ],
  );

  Widget _stacked(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 600),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          if (pages.length > 1) _pages(context),
          _straighten(context),
          _scope(context),
          _actions(context),
        ],
      ),
    ),
  );

  Widget _pages(BuildContext context) => ReaderSegmented(
    height: 36,
    options: [for (final p in pages) (null, context.l10n.cropPage(p + 1))],
    selected: pages.indexOf(draft.page).clamp(0, pages.length - 1),
    onSelect: (i) => onSelectPage(pages[i]),
  );

  Widget _straighten(BuildContext context) => Row(
    children: [
      _angleIcon(),
      const SizedBox(width: 8),
      _angleLabel(context),
      const SizedBox(width: 8),
      Expanded(child: _slider()),
      SizedBox(width: 44, child: _angleValue(context)),
    ],
  );

  Widget _angleIcon() =>
      AppIcon(TablerIcons.rotate, size: 14, color: EncoreColors.textTertiary);

  Widget _angleLabel(BuildContext context) => Text(
    context.l10n.cropStraighten,
    style: EncoreText.sans(size: TextSize.callout),
  );

  Widget _angleValue(BuildContext context) {
    final l10n = context.l10n;
    final degrees = NumberFormat('0.0', l10n.localeName);
    return Text(
      l10n.cropAngle(degrees.format(draft.angle)),
      textAlign: TextAlign.end,
      style: EncoreText.sans(
        size: TextSize.footnote,
        color: EncoreColors.textTertiary,
      ),
    );
  }

  Widget _slider() => SliderTheme(
    data: SliderThemeData(
      activeTrackColor: EncoreColors.amber,
      thumbColor: EncoreColors.amber,
      inactiveTrackColor: EncoreColors.fillStrong,
      overlayShape: SliderComponentShape.noOverlay,
    ),
    // The page's rotation: physical, minus (anticlockwise) on the left in
    // every language.
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: 36,
        child: Slider(
          value: draft.angle,
          min: -10,
          max: 10,
          onChanged: (v) => draft.update(() => draft.angle = v),
        ),
      ),
    ),
  );

  List<String> _scopes(BuildContext context) => [
    pages.length > 1
        ? context.l10n.cropScopeThesePages
        : context.l10n.cropScopeThisPage,
    context.l10n.cropScopeAllPages,
    context.l10n.cropScopeAutoAll,
  ];

  Widget _scope(BuildContext context) => ReaderSegmented(
    height: 36,
    options: [for (final label in _scopes(context)) (null, label)],
    selected: draft.scope,
    onSelect: (i) => draft.update(() => draft.scope = i),
  );

  /// Beside or under the page: Reset and Cancel, then Done the whole
  /// width, so the longer languages fit.
  Widget _actions(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Row(children: [_reset(context), const Spacer(), _cancel(context)]),
      _done(context),
    ],
  );

  Widget _cancel(BuildContext context) => SoftButton(
    label: context.l10n.commonCancel,
    height: 38,
    radius: 10,
    fontSize: 13,
    horizontal: 10,
    bordered: false,
    onTap: onCancel,
  );

  Widget _reset(BuildContext context) => SoftButton(
    label: context.l10n.commonReset,
    height: 38,
    radius: 10,
    fontSize: 13,
    onTap: () => draft.update(() {
      draft.rect = const Rect.fromLTRB(0, 0, 1, 1);
      draft.angle = 0;
    }),
  );

  Widget _done(BuildContext context) => AmberButton(
    label: context.l10n.commonDone,
    height: 38,
    radius: 10,
    fontSize: 13,
    onTap: onDone,
  );
}

/// One choice of which pages to crop, in the column beside the page.
class _ScopeRow extends StatelessWidget {
  const _ScopeRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    width: double.infinity,
    child: Tap(
      onTap: onTap,
      radius: 10,
      color: selected ? Colors.white : EncoreColors.fill,
      child: Center(
        child: Text(
          label,
          style: EncoreText.sans(
            size: TextSize.callout,
            weight: FontWeight.w500,
            color: selected ? EncoreColors.ink : EncoreColors.textSecondary,
          ),
        ),
      ),
    ),
  );
}
