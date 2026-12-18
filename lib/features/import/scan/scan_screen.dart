import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_work.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/library/library_import.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../pages/widgets/floating_toast.dart';
import '../../reader/open_reader.dart';
import '../../report/problem_messages.dart';
import 'scan_camera.dart';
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

class _ScanFlowState extends State<ScanFlow> with WidgetsBindingObserver {
  late final _session = ScanSession(sourcePages: widget.sourcePages);
  late final _name = TextEditingController(text: _session.name);
  final _picker = ImagePicker();

  /// The live camera (phones and tablets).
  late final ScanCamera? _camera = widget.camera && _hasCamera
      ? ScanCamera()
      : null;
  var _reviewing = false;
  var _saving = false;
  var _shooting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_camera?.start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    _session.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final camera = _camera;
    if (camera == null) return;
    // Let the camera go while the app is away; open it again on return.
    // (Not on inactive: the camera's own permission prompt makes the app
    // inactive.)
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      unawaited(camera.stop());
    } else if (state == AppLifecycleState.resumed && !_reviewing) {
      unawaited(camera.start());
    }
  }

  /// Reviewing closes the camera; going back to it opens it again.
  void _review(bool on) {
    setState(() => _reviewing = on);
    final camera = _camera;
    if (camera == null) return;
    unawaited(on ? camera.stop() : camera.start());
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

  /// Takes a photo with the live camera, staying on the camera.
  Future<void> _shoot() async {
    final camera = _camera;
    if (camera == null || _shooting) return;
    _shooting = true;
    try {
      final shot = await camera.takePicture();
      if (shot != null) await _add([shot]);
    } on Object catch (e, stack) {
      if (mounted) {
        showProblemToast(
          appOverlay(context),
          'taking a photo',
          e,
          stack,
          context.l10n.scanCameraUnavailable,
        );
      }
    } finally {
      _shooting = false;
    }
  }

  Future<void> _pick() async {
    try {
      await _add(
        await AppWork.during(() => _picker.pickMultiImage(maxWidth: 3000)),
      );
    } on Object catch (e, stack) {
      if (mounted) {
        showProblemToast(
          appOverlay(context),
          'adding photos',
          e,
          stack,
          context.l10n.scanPhotosFailed,
        );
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
    } on Object catch (e, stack) {
      if (mounted) {
        showProblemToast(
          appOverlay(context),
          'saving a scan',
          e,
          stack,
          context.l10n.scanSaveFailed,
        );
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
                      onAddPage: () => _review(false),
                      onSave: _saving ? () {} : _save,
                    )
                  : CaptureView(
                      session: _session,
                      page: _page,
                      camera: _camera,
                      photosOnly: widget.camera && _camera == null,
                      onShoot: _camera == null ? null : _shoot,
                      onPick: widget.camera ? _pick : null,
                      // With pages captured, closing the camera goes back to
                      // them.
                      onClose: () => _session.count > 0
                          ? _review(true)
                          : Navigator.of(context).maybePop(),
                      onDone: () => _review(true),
                    ),
            ),
            if (_saving)
              const Positioned.fill(
                child: ColoredBox(
                  color: EncoreColors.scrim,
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
