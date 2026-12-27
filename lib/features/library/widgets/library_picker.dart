import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../library_actions.dart';
import 'library_menu.dart';

/// The library being shown, above the Scores and Setlists lists.
///
/// With one library (at first "My library") it's a small amber label that
/// opens the library menu. Once there are more, the row lists All and
/// every library, the one shown in amber, and a tap switches; its ⋯ opens
/// the menu (new, rename, delete). When that row doesn't fit, it's the
/// label again ("All Libraries" in grey).
class LibraryPicker extends StatelessWidget {
  const LibraryPicker({this.onShareList, super.key});

  /// Share score list… in the menu; no such item without it.
  final VoidCallback? onShareList;

  static const _gap = 14.0;

  /// Books icon and the ⋯ button, with their gaps.
  static const _chrome = 13 + _gap + 30.0;

  static TextStyle _style(Color color) => EncoreText.label(color: color);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Library.shared,
    builder: (context, _) => LayoutBuilder(
      builder: (context, box) {
        final l10n = context.l10n;
        final library = Library.shared;
        if (library.hasOneLibrary) {
          return _Label(
            name: libraryName(l10n, library.libraries.single),
            amber: true,
            onShareList: onShareList,
          );
        }
        final current = library.currentLibrary;
        final names = [
          ('', l10n.libraryAll),
          for (final l in library.libraries) (l.uid, libraryName(l10n, l)),
        ];
        final scaler = MediaQuery.textScalerOf(context);
        final width =
            _chrome +
            names.fold(0.0, (w, n) => w + _width(n.$2, scaler) + _gap);
        if (width > box.maxWidth) {
          return _Label(
            name: current == null
                ? l10n.libraryAll
                : libraryName(l10n, current),
            amber: current != null,
            onShareList: onShareList,
          );
        }
        return _Row(
          names: names,
          current: library.current,
          onShareList: onShareList,
        );
      },
    ),
  );

  static double _width(String text, TextScaler scaler) {
    final p = TextPainter(
      textScaler: scaler,
      text: TextSpan(text: text, style: _style(Colors.white)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final w = p.width;
    p.dispose();
    return w;
  }
}

/// The library's name with a chevron; opens the library menu.
class _Label extends StatelessWidget {
  const _Label({
    required this.name,
    required this.amber,
    required this.onShareList,
  });

  final String name;
  final bool amber;
  final VoidCallback? onShareList;

  @override
  Widget build(BuildContext context) {
    final color = amber ? EncoreColors.amber : EncoreColors.textTertiary;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Tooltip(
        message: context.l10n.libraryPickerTooltip,
        child: Builder(
          builder: (anchor) => Tap(
            radius: 8,
            onTap: () =>
                unawaited(showLibraryMenu(anchor, onShareList: onShareList)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(TablerIcons.books, size: 13, color: color),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      name,
                      overflow: TextOverflow.ellipsis,
                      style: LibraryPicker._style(color),
                    ),
                  ),
                  const SizedBox(width: 4),
                  AppIcon(
                    TablerIcons.chevron_down,
                    size: 11,
                    color: EncoreColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// All and every library in a row, [current] in amber and underlined.
class _Row extends StatelessWidget {
  const _Row({
    required this.names,
    required this.current,
    required this.onShareList,
  });

  /// (uid, name) pairs, '' for All Libraries.
  final List<(String, String)> names;
  final String current;
  final VoidCallback? onShareList;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AppIcon(TablerIcons.books, size: 13, color: EncoreColors.textMuted),
      for (final (uid, name) in names) ...[
        const SizedBox(width: LibraryPicker._gap),
        _name(uid, name),
      ],
      const SizedBox(width: 4),
      Tooltip(
        message: context.l10n.libraryPickerTooltip,
        child: Builder(
          builder: (anchor) => Tap(
            radius: 8,
            onTap: () =>
                unawaited(showLibraryMenu(anchor, onShareList: onShareList)),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: AppIcon(
                TablerIcons.dots,
                size: 13,
                color: EncoreColors.textTertiary,
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _name(String uid, String name) {
    final on = uid == current;
    return Tap(
      radius: 6,
      onTap: () => Library.shared.switchLibrary(uid),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              width: 1.5,
              color: on ? EncoreColors.amber : Colors.transparent,
            ),
          ),
        ),
        child: Text(
          name,
          maxLines: 1,
          style: LibraryPicker._style(
            on ? EncoreColors.amber : EncoreColors.textMuted,
          ),
        ),
      ),
    );
  }
}
