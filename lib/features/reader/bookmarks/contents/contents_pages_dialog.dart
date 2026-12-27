import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/app_work.dart';
import '../../../../core/error_log.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/own_route.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../face/face_turner.dart';

/// Rows of cells read from a contents page: title, page and perhaps composer.
typedef ContentsRows = List<List<String>>;

/// Lets the user pick the pages that list a book's pieces, of [pageCount]
/// drawn by [pageView] (1-based), or photos of them, and reads those.
/// Returns what they list, or null when cancelled.
Future<ContentsRows?> showContentsPages(
  BuildContext context, {
  required int pageCount,
  required Widget Function(int page) pageView,
  required Future<ContentsRows> Function(int page) readPage,
  required Future<ContentsRows> Function(Uint8List photo) readPhoto,
}) => showDialog<ContentsRows>(
  context: context,
  barrierDismissible: false,
  barrierColor: EncoreColors.scrim,
  builder: (context) => Dialog(
    backgroundColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.all(16),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760, maxHeight: 820),
      child: FrostedPanel(
        padding: const EdgeInsets.all(16),
        child: ContentsPagesView(
          pageCount: pageCount,
          pageView: pageView,
          readPage: readPage,
          readPhoto: readPhoto,
        ),
      ),
    ),
  ),
);

class ContentsPagesView extends StatefulWidget {
  const ContentsPagesView({
    required this.pageCount,
    required this.pageView,
    required this.readPage,
    required this.readPhoto,
    super.key,
  });

  final int pageCount;
  final Widget Function(int page) pageView;
  final Future<ContentsRows> Function(int page) readPage;
  final Future<ContentsRows> Function(Uint8List photo) readPhoto;

  @override
  State<ContentsPagesView> createState() => _ContentsPagesViewState();
}

class _ContentsPagesViewState extends State<ContentsPagesView> {
  /// The pages picked, from 1.
  final _picked = <int>{};
  final _picker = ImagePicker();
  var _reading = false;

  /// What was read had no pieces on it.
  var _nothing = false;

  bool get _hasCamera => Platform.isAndroid || Platform.isIOS;

  void _toggle(int page) => setState(() {
    _nothing = false;
    if (!_picked.remove(page)) _picked.add(page);
  });

  /// Reads each of [from] with [read], and closes with what they list.
  Future<void> _read<T>(
    Iterable<T> from,
    Future<ContentsRows> Function(T) read,
  ) async {
    if (_reading) return;
    setState(() {
      _reading = true;
      _nothing = false;
    });
    final rows = <List<String>>[];
    for (final one in from) {
      try {
        rows.addAll(await read(one));
      } on Object catch (e, stack) {
        ErrorLog.record('reading a contents page', e, stack);
      }
      if (!mounted) return;
    }
    // A page number somewhere: other pages have text on them too.
    if (rows.any((r) => r[1].isNotEmpty)) {
      return closeOwnRoute(context, rows);
    }
    setState(() {
      _reading = false;
      _nothing = true;
    });
  }

  Future<void> _photos({required bool camera}) async {
    if (_reading) return;
    final List<XFile> files;
    try {
      files = await AppWork.during(
        camera ? _takePhoto : () => _picker.pickMultiImage(maxWidth: 3000),
      );
    } on Object catch (e, stack) {
      ErrorLog.record('adding photos of a contents page', e, stack);
      if (mounted) setState(() => _nothing = true);
      return;
    }
    if (files.isEmpty || !mounted) return;
    await _read(files, (f) async => widget.readPhoto(await f.readAsBytes()));
  }

  /// With the face gestures' camera closed: only one can be open.
  Future<List<XFile>> _takePhoto() async {
    final freed = FaceTurner.shared.hold();
    try {
      await freed;
      final photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 3000,
      );
      return [?photo];
    } finally {
      FaceTurner.shared.release();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget photos(String label, IconData icon, {required bool camera}) =>
        SoftButton(
          label: label,
          icon: icon,
          height: 40,
          radius: 10,
          fontSize: 13,
          horizontal: 12,
          onTap: () => _photos(camera: camera),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text(
          l10n.contentsTitle,
          style: EncoreText.serif(size: TextSize.headline),
        ),
        Text(
          l10n.contentsHint,
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.textTertiary,
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (_hasCamera)
              photos(l10n.contentsTakePhoto, TablerIcons.camera, camera: true),
            photos(l10n.scanAddPhotos, TablerIcons.photo_plus, camera: false),
          ],
        ),
        Expanded(
          child: AbsorbPointer(
            absorbing: _reading,
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 170,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.68,
              ),
              itemCount: widget.pageCount,
              itemBuilder: (context, i) => _page(l10n, i + 1),
            ),
          ),
        ),
        if (_nothing)
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.contentsNothing,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.attention,
              ),
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: 8,
          children: [
            SoftButton(
              label: l10n.commonCancel,
              height: 44,
              radius: 12,
              onTap: () => Navigator.of(context).pop(),
            ),
            Flexible(
              child: AmberButton(
                label: _reading
                    ? l10n.contentsReading
                    : l10n.contentsRead(_picked.length),
                height: 44,
                radius: 12,
                onTap: _picked.isEmpty || _reading
                    ? null
                    : () => _read(_picked.toList()..sort(), widget.readPage),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _page(AppLocalizations l10n, int page) {
    final picked = _picked.contains(page);
    return Semantics(
      selected: picked,
      label: l10n.findPage(page),
      child: Tap(
        onTap: () => _toggle(page),
        radius: 10,
        color: picked ? EncoreColors.fillActive : Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            spacing: 4,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [widget.pageView(page), if (picked) const _Check()],
                ),
              ),
              ExcludeSemantics(
                child: Text(
                  '$page',
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: picked
                        ? EncoreColors.textPrimary
                        : EncoreColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// On a page that's picked.
class _Check extends StatelessWidget {
  const _Check();

  @override
  Widget build(BuildContext context) => const Align(
    alignment: AlignmentDirectional.topEnd,
    child: Padding(
      padding: EdgeInsets.all(4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: EncoreColors.amber,
          shape: BoxShape.circle,
        ),
        child: Padding(
          padding: EdgeInsets.all(4),
          child: AppIcon(TablerIcons.check, size: 14, color: EncoreColors.ink),
        ),
      ),
    ),
  );
}
