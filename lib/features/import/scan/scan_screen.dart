import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library_import.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../pages/widgets/floating_toast.dart';
import '../../reader/open_reader.dart';
import 'scan_models.dart';
import 'scan_processing.dart';
import 'widgets/capture_view.dart';
import 'widgets/review_view.dart';

/// Scan sheet music with the camera: photograph pages (the page edges are
/// found in each photo), then review them (reorder, crop corners, rotate,
/// contrast, black and white) and save them as a new score. With a
/// [pageBuilder] (tests) stand-in pages replace the camera and nothing is
/// saved.
class ScanScreen extends StatelessWidget {
  const ScanScreen({this.sourcePages, this.pageBuilder, super.key});

  /// Pages the stand-in source has when [pageBuilder] is given (default 4).
  final int? sourcePages;

  /// Draws a stand-in photo's page; tests pass one to skip the camera.
  final ScanPageBuilder? pageBuilder;

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const ScanScreen()));

  @override
  Widget build(BuildContext context) {
    final builder = pageBuilder;
    return Scaffold(
      backgroundColor: EncoreColors.night,
      body: builder != null
          ? ScanFlow(sourcePages: sourcePages ?? 4, page: builder)
          : const ScanFlow(sourcePages: 1, camera: true),
    );
  }
}

/// Capture and review steps over one [ScanSession].
class ScanFlow extends StatefulWidget {
  const ScanFlow({
    required this.sourcePages,
    this.page,
    this.camera = false,
    super.key,
  });

  final int sourcePages;

  /// Stand-in pages (tests); the camera's photos when null.
  final ScanPageBuilder? page;

  /// Take real photos and save a real score.
  final bool camera;

  @override
  State<ScanFlow> createState() => _ScanFlowState();
}

class _ScanFlowState extends State<ScanFlow> {
  late final _session = ScanSession(sourcePages: widget.sourcePages);
  late final _name = TextEditingController(text: _session.name);
  final _picker = ImagePicker();
  var _reviewing = false;
  var _saving = false;

  @override
  void dispose() {
    _session.dispose();
    _name.dispose();
    super.dispose();
  }

  Widget _photo(BuildContext context, int n) =>
      n >= 1 && n <= _session.photos.length
      ? Image.memory(
          _session.photos[n - 1],
          fit: BoxFit.fill,
          gaplessPlayback: true,
        )
      : const ColoredBox(color: Colors.white);

  ScanPageBuilder get _page => widget.page ?? _photo;

  bool get _hasCamera => Platform.isAndroid || Platform.isIOS;

  Future<void> _add(List<XFile> files) async {
    for (final f in files) {
      final bytes = await f.readAsBytes();
      final corners = await findPageCorners(bytes);
      if (!mounted) return;
      _session.addPhoto(bytes, corners);
    }
  }

  Future<void> _shoot() async {
    try {
      if (!_hasCamera) return await _pick();
      final shot = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 3000,
        imageQuality: 90,
      );
      if (shot != null) await _add([shot]);
    } on Object catch (e) {
      if (mounted) {
        showFloatingToast(context, context.l10n.scanCameraUnavailable('$e'));
      }
    }
  }

  Future<void> _pick() async {
    try {
      await _add(await _picker.pickMultiImage(maxWidth: 3000));
    } on Object catch (e) {
      if (mounted) {
        showFloatingToast(context, context.l10n.scanPhotosFailed('$e'));
      }
    }
  }

  Future<void> _save() async {
    if (!widget.camera) {
      showFloatingToast(context, _session.savedMessage(context.l10n));
      await Navigator.of(context).maybePop();
      return;
    }
    setState(() => _saving = true);
    try {
      final s = _session;
      final pages = <Uint8List>[];
      for (final p in s.pages) {
        pages.add(
          await processScan(s.photos[p.sourcePage - 1], (
            corners: p.corners,
            quarterTurns: p.quarterTurns,
            contrast: s.contrast,
            blackAndWhite: s.blackAndWhite,
          )),
        );
      }
      final title = s.name.trim().isEmpty
          ? defaultScanName(DateTime.now())
          : s.name.trim();
      final score = await Library.shared.importImages(pages, title: title);
      if (!mounted) return;
      showFloatingToast(context, s.savedMessage(context.l10n));
      Navigator.of(context).pop();
      replaceReader(context, score);
    } on Object catch (e) {
      if (mounted) {
        showFloatingToast(context, context.l10n.scanSaveFailed('$e'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: _session,
        builder: (context, _) => Stack(
          children: [
            Positioned.fill(
              child: _reviewing
                  ? ReviewView(
                      session: _session,
                      page: _page,
                      name: _name,
                      onClose: () => Navigator.of(context).maybePop(),
                      onAddPage: () => setState(() => _reviewing = false),
                      onSave: _saving ? () {} : _save,
                    )
                  : CaptureView(
                      session: _session,
                      page: _page,
                      onShoot: widget.camera ? _shoot : null,
                      onPick: widget.camera ? _pick : null,
                      // With pages captured, closing the camera goes back to
                      // them.
                      onClose: () => _session.count > 0
                          ? setState(() => _reviewing = true)
                          : Navigator.of(context).maybePop(),
                      onDone: () => setState(() => _reviewing = true),
                    ),
            ),
            if (_saving)
              const Positioned.fill(
                child: ColoredBox(
                  color: Color(0x99000000),
                  child: Center(
                    child: CircularProgressIndicator(color: EncoreColors.amber),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
