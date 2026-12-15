import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A Note button's note, open while reading: a small card under the button
/// (over it when there's more room there), always inside the screen; a long
/// note scrolls in it. A press anywhere else closes it ([onClose]). Fills
/// its parent, which should cover the page view.
class NoteCardLayer extends StatefulWidget {
  const NoteCardLayer({
    required this.title,
    required this.text,
    required this.at,
    required this.locate,
    required this.onClose,
    this.onEdit,
    super.key,
  });

  final String title;
  final String text;

  /// Where the button is in this layer; null centers the card.
  final Rect? at;

  /// Where the button is now: asked again after the window changes shape,
  /// as the page moves with it.
  final ValueGetter<Rect?> locate;
  final VoidCallback onClose;

  /// The pencil; null leaves it out.
  final VoidCallback? onEdit;

  @override
  State<NoteCardLayer> createState() => _NoteCardLayerState();
}

class _NoteCardLayerState extends State<NoteCardLayer> {
  late Rect? _at = widget.at;
  final _scroll = ScrollController();
  Size? _size;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    final resized = _size != null && _size != size;
    _size = size;
    if (!resized) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.locate() case final at?) setState(() => _at = at);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final safe = MediaQuery.paddingOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        // Closes on the press, as the popovers do.
        Semantics(
          button: true,
          label: l10n.commonClose,
          onTap: widget.onClose,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              if (e.buttons & kPrimaryButton != 0) widget.onClose();
            },
          ),
        ),
        CustomSingleChildLayout(
          delegate: _NextTo(at: _at, margin: safe + const EdgeInsets.all(12)),
          child: FrostedPanel(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(l10n),
                const SizedBox(height: 8),
                Flexible(child: _body()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _header(AppLocalizations l10n) => Row(
    children: [
      Expanded(
        child: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.serif(size: TextSize.title),
        ),
      ),
      if (widget.onEdit case final edit?)
        RoundIconButton(
          icon: TablerIcons.pencil,
          tooltip: l10n.marksNoteEdit,
          size: 36,
          iconSize: 16,
          background: EncoreColors.fillRaised,
          onTap: edit,
        ),
    ],
  );

  Widget _body() => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: ColoredBox(
      color: EncoreColors.fill,
      // The bar shows only when there's more to scroll to.
      child: Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text(widget.text, style: EncoreText.sans(size: TextSize.body)),
        ),
      ),
    ),
  );
}

/// Puts the card under [at], or over it when it doesn't fit there, centered
/// on it as far as [margin] allows.
class _NextTo extends SingleChildLayoutDelegate {
  _NextTo({required this.at, required this.margin});

  final Rect? at;
  final EdgeInsets margin;

  static const _width = 320.0;
  static const _maxHeight = 420.0;

  /// With less room than this both under and over the button, the card
  /// covers it instead of shrinking further.
  static const _minHeight = 160.0;
  static const _gap = 10.0;

  double _under(double height) => height - margin.bottom - at!.bottom - _gap;
  double get _over => at!.top - _gap - margin.top;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) {
    final w = math.max(0.0, math.min(_width, c.maxWidth - margin.horizontal));
    var h = math.max(0.0, c.maxHeight - margin.vertical);
    if (at != null) {
      final room = math.max(_under(c.maxHeight), _over);
      if (room >= _minHeight) h = math.min(h, room);
    }
    return BoxConstraints(
      minWidth: w,
      maxWidth: w,
      maxHeight: math.min(h, _maxHeight),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size child) {
    final maxX = math.max(margin.left, size.width - margin.right - child.width);
    final maxY = math.max(
      margin.top,
      size.height - margin.bottom - child.height,
    );
    final a = at;
    final x = (a?.center.dx ?? size.width / 2) - child.width / 2;
    final y = a == null
        ? (size.height - child.height) / 2
        : child.height <= _under(size.height) || child.height > _over
        ? a.bottom + _gap
        : a.top - _gap - child.height;
    return Offset(x.clamp(margin.left, maxX), y.clamp(margin.top, maxY));
  }

  @override
  bool shouldRelayout(_NextTo old) => old.at != at || old.margin != margin;
}
