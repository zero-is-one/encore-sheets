import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_work.dart';
import '../../../core/error_log.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/library/library_import.dart';
import '../../../core/library/pdf_sources.dart';
import '../../../core/own_route.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/unsaved_work.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../face/face_turner.dart';
import '../../pages/widgets/floating_toast.dart';
import '../../report/problem_messages.dart';
import 'scan_camera.dart';
import 'scan_draft.dart';
import 'scan_models.dart';
import 'scan_namer.dart';
import 'scan_processing.dart';
import 'widgets/capture_view.dart';
import 'widgets/review_view.dart';
import 'widgets/scan_photo.dart';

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

  /// Returns the new score, for the caller to open, if one was saved.
  static Future<Score?> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<Score>(builder: (_) => const ScanScreen()));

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
  late final ScanNamer _names;
  final _picker = ImagePicker();

  /// The live camera (phones and tablets).
  late final ScanCamera? _camera = widget.camera && _hasCamera
      ? ScanCamera()
      : null;
  var _reviewing = false;
  var _saving = false;
  var _shooting = false;

  /// The face gestures' camera is closed: only one can be open.
  late final Future<void> _freed;

  /// The photo being taken, and the photos being read, done at the latest
  /// when these are.
  Future<void> _taken = Future.value();
  Future<void> _added = Future.value();

  /// Photos being taken or read, not pages yet.
  int _coming = 0;

  Future<void> _bringIn(Future<void> Function() work) async {
    if (!mounted) return;
    void count(int by) {
      setState(() => _coming += by);
      _protect();
    }

    count(1);
    try {
      await work();
    } finally {
      if (mounted) count(-1);
    }
  }

  /// Done once no photo is on its way in any more.
  Future<void> _allIn() async {
    while (mounted && _coming > 0) {
      await _taken;
      await Future<void>.delayed(Duration.zero);
      await _added;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _names = ScanNamer(_session);
    _session.addListener(_photosChanged);
    if (widget.camera) _settling = _settle();
    if (_camera != null) {
      _freed = FaceTurner.shared.hold();
      unawaited(_openCamera());
    }
  }

  Future<void> _openCamera() async {
    await _freed;
    if (mounted && !_reviewing) await _camera?.start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_camera case final camera?) {
      unawaited(camera.stop().whenComplete(FaceTurner.shared.release));
      camera.dispose();
    }
    UnsavedWork.setUnfinished(_photos, on: false);
    _names.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden) _keepDraft();
    final camera = _camera;
    if (camera == null) return;
    // Let the camera go while the app is away; open it again on return.
    // (Not on inactive: the camera's own permission prompt makes the app
    // inactive.)
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      unawaited(camera.stop());
    } else if (state == AppLifecycleState.resumed && !_reviewing) {
      unawaited(_openCamera());
    }
  }

  /// Reviewing closes the camera, once it has taken the photo it's taking;
  /// going back to it opens it again.
  Future<void> _review(bool on) async {
    setState(() => _reviewing = on);
    final camera = _camera;
    if (camera == null) return;
    if (!on) return _openCamera();
    await _taken;
    if (mounted && _reviewing) await camera.stop();
  }

  Widget _photo(BuildContext context, int n) =>
      n >= 1 && n <= _session.photos.length
      ? ScanPicture(_session.photos[n - 1])
      : const ColoredBox(color: Colors.white);

  ScanPageBuilder get _page => widget.page ?? _photo;

  bool get _hasCamera => Platform.isAndroid || Platform.isIOS;

  Future<void> _add(List<XFile> files) => _bringIn(() {
    Future<void> read() async {
      final unread = <String>[];
      for (final f in files) {
        final photo = await readPhoto(await f.readAsBytes());
        if (!mounted) return;
        if (photo case (final bytes, final found)?) {
          _session.addPhoto(bytes, found.corners, found.aspect);
        } else {
          unread.add(f.name);
        }
      }
      if (unread.isEmpty || !mounted) return;
      showFloatingToast(
        context,
        context.l10n.scanPhotoSkipped(unread.join(', ')),
      );
    }

    // After the ones before, so the pages keep their order.
    final done = _added.then((_) => read());
    _added = done.catchError((Object _) {});
    return done;
  });

  /// Takes a photo with the live camera, staying on the camera.
  Future<void> _shoot() async {
    final camera = _camera;
    if (camera == null || _shooting) return;
    await _bringIn(() => _take(camera));
  }

  Future<void> _take(ScanCamera camera) async {
    _shooting = true;
    try {
      final XFile? shot;
      try {
        final taking = camera.takePicture();
        _taken = taking.then((_) {}, onError: (Object _) {});
        shot = await taking;
      } finally {
        // The next photo needn't wait for this one to be read.
        _shooting = false;
      }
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
    }
  }

  Future<void> _pick() async {
    if (_settling != null && !await _whenSettled()) return;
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

  /// The photos not saved yet, those still coming in too: a link, a file or
  /// closing the app asks first (or waits for the score being made of them).
  late final Unfinished _photos = Unfinished(() async {
    if (_saving) {
      await _saved;
      if (!UnsavedWork.unfinished.value.contains(_photos)) return true;
    }
    await _allIn();
    // None could be read.
    if (!mounted || _session.count == 0) return true;
    final discard = await _askDiscard();
    if (discard) UnsavedWork.setUnfinished(_photos, on: false);
    return discard;
  });

  /// The photos on disk, should the system end the app.
  final _draft = ScanDraft();
  int _drafted = 0;

  void _protect() =>
      UnsavedWork.setUnfinished(_photos, on: _session.count > 0 || _coming > 0);

  void _photosChanged() {
    final count = _session.count;
    _protect();
    if (count == _drafted) return;
    _drafted = count;
    _keepDraft();
  }

  void _keepDraft() {
    // Before any photo, one left from last time may still be offered.
    if (!widget.camera || _saving || _session.photos.isEmpty) return;
    unawaited(_draft.keep(_session));
  }

  /// Finding out whether a scan was left unsaved, and what becomes of it: no
  /// photos meanwhile, as its own are numbered from the first. Done with
  /// whether the scanner is empty; null from then on.
  Future<bool>? _settling;

  Future<bool> _settle() async {
    await _offerDraft();
    if (!mounted) return false;
    setState(() => _settling = null);
    if (_session.count == 0) return true;
    unawaited(_review(true));
    return false;
  }

  /// Something waits for [_settling].
  bool _held = false;

  /// Waits for [_settling]; whether what was asked for may go on. Only the
  /// first thing asked for does, and not once the photos left are reviewed.
  Future<bool> _whenSettled() async {
    if (_held) return false;
    _held = true;
    try {
      return await (_settling ?? Future.value(true));
    } finally {
      _held = false;
    }
  }

  /// The last scan was never saved: goes on with it, if that's wanted.
  Future<void> _offerDraft() async {
    try {
      final left = await _draft.read();
      if (left == null || !mounted || _session.photos.isNotEmpty) return;
      final l10n = context.l10n;
      final pages = (left['pages']! as List).length;
      if (await confirmDestructive(
        context,
        title: l10n.draftContinueTitle,
        body: '${left['name']} · ${l10n.commonPageCount(pages)}',
        action: l10n.browseDiscardEdits,
        cancel: l10n.draftContinue,
      )) {
        return await _draft.clear();
      }
      // Something else took the scanner away: offered again next time.
      if (!mounted) return;
      await _draft.putBack(left, _session);
      if (!mounted) return;
      _names.show();
    } on Object catch (e, stack) {
      ErrorLog.record('reading an unsaved scan', e, stack);
      await _draft.clear();
    }
  }

  Future<void> _saved = Future.value();

  Future<void> _save() => _saved = _makeScore();

  Future<void> _makeScore() async {
    if (!widget.camera) {
      showFloatingToast(context, _session.savedMessage(context.l10n));
      Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    try {
      // A photo just taken is still on its way in.
      await _taken;
      await Future<void>.delayed(Duration.zero);
      await _added;
      if (!mounted) return;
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
      final score = await Library.shared.importImages(
        pages,
        title: title,
        composer: s.composer.trim(),
        source: const PdfSource(origin: PdfOrigin.scan),
      );
      unawaited(_draft.clear());
      UnsavedWork.setUnfinished(_photos, on: false);
      if (!mounted) return;
      showFloatingToast(context, s.savedMessage(context.l10n));
      closeOwnRoute(context, score);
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

  /// Back, also the system's, with pages taken: from the camera to them,
  /// and from them only once it's sure they can go (the photos are kept
  /// nowhere else). The first photo still coming in is waited for.
  Future<void> _back() async {
    if (_saving || _waiting) return;
    if (_session.count == 0) {
      _waiting = true;
      await _allIn();
      _waiting = false;
      if (!mounted) return;
      if (_session.count == 0) return closeOwnRoute(context);
    }
    if (!_reviewing) return _review(true);
    // One question, should a link or a file ask as well.
    if (await _photos.ask()! && mounted) closeOwnRoute(context);
  }

  /// Back waits for the first photo.
  bool _waiting = false;

  Future<bool> _askDiscard() async {
    final l10n = context.l10n;
    final discard = await confirmDestructive(
      context,
      title: l10n.browseDiscardEditsTitle,
      body: '${_session.name} · ${l10n.commonPageCount(_session.count)}',
      action: l10n.browseDiscardEdits,
      cancel: l10n.browseKeepEditing,
    );
    if (discard) await _draft.clear();
    return discard;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _session,
    builder: (context, _) => PopScope(
      canPop: _session.count == 0 && _coming == 0 && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_back());
      },
      child: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: _reviewing
                  ? ReviewView(
                      session: _session,
                      page: _page,
                      names: _names,
                      onClose: () => Navigator.of(context).maybePop(),
                      onAddPage: () => _review(false),
                      onSave: _saving ? () {} : _save,
                    )
                  : CaptureView(
                      session: _session,
                      page: _page,
                      camera: _camera,
                      photosOnly: widget.camera && _camera == null,
                      whenReady: _settling == null ? null : _whenSettled,
                      onShoot: _camera == null ? null : _shoot,
                      onPick: widget.camera ? _pick : null,
                      onClose: () => Navigator.of(context).maybePop(),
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
    ),
  );
}
