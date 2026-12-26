import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../storage/save_trouble.dart';
import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';
import 'encore_widgets.dart';

enum _Warning { none, bar, icon }

/// The app ([child]) with a bar under it while changes aren't saved
/// ([SaveTrouble]), until they are. The app gets the room that's left, so
/// the bar never covers the music or a control. While a page is locked for
/// performing ([lock]) there's only a small icon in the corner, which
/// takes no touches.
class SaveWarningFrame extends StatefulWidget {
  const SaveWarningFrame({
    required this.child,
    required this.onFreeUp,
    super.key,
  });

  final Widget child;

  /// Free up space was tapped.
  final VoidCallback onFreeUp;

  static final _locked = <Object>{};
  static final _lockTick = ValueNotifier(0);

  /// Says whether [reader]'s page is locked for performing. (Can be called
  /// while building.)
  static void lock(Object reader, bool on) {
    if (on ? _locked.add(reader) : _locked.remove(reader)) {
      scheduleMicrotask(() => _lockTick.value++);
    }
  }

  @override
  State<SaveWarningFrame> createState() => _SaveWarningFrameState();
}

class _SaveWarningFrameState extends State<SaveWarningFrame> {
  late final _changes = Listenable.merge([
    SaveTrouble.shared,
    SaveWarningFrame._lockTick,
  ]);
  _Warning _shown = _Warning.none;

  /// Fingers, pens and buttons down now.
  final _down = <int>{};

  @override
  void initState() {
    super.initState();
    _shown = _wanted;
    _changes.addListener(_changed);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    _changes.removeListener(_changed);
    super.dispose();
  }

  static _Warning get _wanted => !SaveTrouble.shared.active
      ? _Warning.none
      : SaveWarningFrame._locked.isNotEmpty
      ? _Warning.icon
      : _Warning.bar;

  /// The page changes size as the bar comes and goes, so that waits for
  /// the end of a stroke or a drag.
  void _pointer(PointerEvent e) {
    if (e is PointerDownEvent) {
      _down.add(e.pointer);
    } else if (e is PointerUpEvent || e is PointerCancelEvent) {
      _down.remove(e.pointer);
      if (_down.isEmpty && _wanted != _shown) _changed();
    }
  }

  void _changed() {
    if (!mounted) return;
    setState(() {
      if (_down.isEmpty) _shown = _wanted;
    });
  }

  static bool get _tablet =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  static String _text(AppLocalizations l10n) {
    final trouble = SaveTrouble.shared;
    if (trouble.cause == SaveCause.other) return l10n.saveWarningOther;
    if (trouble.low) {
      return _tablet ? l10n.saveWarningLowTablet : l10n.saveWarningLowComputer;
    }
    return _tablet ? l10n.saveWarningFullTablet : l10n.saveWarningFullComputer;
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context);
    final bar = _shown == _Warning.bar;
    // Known beforehand, so the app can be told what's left for it.
    final lines = screen.size.width < 520 ? 3 : 2;
    final height = !bar
        ? 0.0
        : math.max(
                52,
                screen.textScaler.scale(TextSize.callout) * 1.4 * lines + 12,
              ) +
              screen.padding.bottom;
    return Column(
      children: [
        // Always the same widgets around the app, so it's never built
        // afresh.
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              MediaQuery(
                data: bar ? _above(screen, height) : screen,
                child: widget.child,
              ),
              if (_shown == _Warning.icon)
                PositionedDirectional(
                  top: screen.padding.top + 4,
                  end: 4,
                  child: IgnorePointer(child: _icon(context)),
                ),
            ],
          ),
        ),
        if (bar) SizedBox(height: height, child: _bar(context, lines)),
      ],
    );
  }

  /// [screen] without the [height] at its bottom.
  static MediaQueryData _above(MediaQueryData screen, double height) {
    EdgeInsets less(EdgeInsets e) =>
        e.copyWith(bottom: math.max(0, e.bottom - height));
    return screen.copyWith(
      size: Size(screen.size.width, math.max(0, screen.size.height - height)),
      padding: less(screen.padding),
      viewPadding: less(screen.viewPadding),
      viewInsets: less(screen.viewInsets),
      systemGestureInsets: less(screen.systemGestureInsets),
    );
  }

  Widget _icon(BuildContext context) => Semantics(
    liveRegion: true,
    label: _text(context.l10n),
    child: Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.8),
        shape: BoxShape.circle,
      ),
      child: const AppIcon(
        TablerIcons.alert_triangle,
        size: 11,
        color: EncoreColors.attention,
      ),
    ),
  );

  Widget _bar(BuildContext context, int lines) {
    final l10n = context.l10n;
    return Material(
      color: EncoreColors.ink,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: EncoreColors.attention.withValues(alpha: 0.12),
          border: const Border(top: BorderSide(color: EncoreColors.attention)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const AppIcon(
                  TablerIcons.alert_triangle,
                  size: 16,
                  color: EncoreColors.attention,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _text(l10n),
                      maxLines: lines,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(size: TextSize.callout),
                    ),
                  ),
                ),
                if (SaveTrouble.shared.cause == SaveCause.full) ...[
                  const SizedBox(width: 12),
                  AmberButton(
                    label: l10n.saveWarningFreeUp,
                    height: 36,
                    radius: 10,
                    fontSize: 12.5,
                    horizontal: 12,
                    onTap: widget.onFreeUp,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
