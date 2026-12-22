import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/storage/app_storage.dart';
import '../reader/widgets/reader_dialogs.dart';
import '../sync/ui/backup_panel.dart';
import 'backup_actions.dart';
import 'backup_nav.dart';
import 'pages/add_place_page.dart';
import 'pages/backup_home_page.dart';
import 'pages/place_page.dart';
import 'places/backup_places.dart';
import 'places/backup_upload.dart';
import 'places/copy_groups.dart';

/// The Backup card: how the library is backed up and where
/// ([BackupHomePage]), and from it a page for each place, for what a
/// backup holds, and for restoring one.
class BackupCard extends StatefulWidget {
  const BackupCard({
    required this.onClose,
    this.onToast,
    this.onOpenMerge,
    super.key,
  });

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  /// Opens Tools › Sync at Merge from a backup.
  final VoidCallback? onOpenMerge;

  static bool _atRestore = false;
  static String? _atPlace;
  static bool _atAdd = false;

  /// Opens the next card at Restore.
  static void showRestore() => _atRestore = true;

  /// Opens the next card at the place [id].
  static void showPlace(String id) => _atPlace = id;

  /// Opens the next card at Add a place.
  static void showAddPlace() => _atAdd = true;

  @override
  State<BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends State<BackupCard> implements BackupNav {
  /// The pages open over the first one.
  final _steps = <BackupStep>[];
  late int _tab;
  bool _busy = false;

  @override
  late final CopyFinder finder = CopyFinder(BackupPlaces.shared);
  @override
  int? libraryBytes;
  @override
  int? audioBytes;

  @override
  void initState() {
    super.initState();
    _tab = BackupCard._atRestore ? 1 : 0;
    if (BackupPlaces.shared.byId(BackupCard._atPlace) case final p?) {
      _steps.add(placeStep(this, p.id));
    } else if (BackupCard._atAdd) {
      _steps.add(addPlaceStep(this));
    }
    BackupCard._atRestore = false;
    BackupCard._atPlace = null;
    BackupCard._atAdd = false;
    unawaited(_measure());
    unawaited(finder.look());
  }

  /// Kept, as the reader this is on may close it once its score is gone.
  late NavigatorState _navigator;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _navigator = Navigator.of(context, rootNavigator: true);
  }

  @override
  void dispose() {
    finder.dispose();
    super.dispose();
  }

  /// Adds up the sizes of the library's files in a background isolate.
  Future<void> _measure() async {
    final root = AppStorage.root;
    if (root == null) {
      libraryBytes = audioBytes = 0;
      return;
    }
    try {
      final (all, audio) = await _sizesIn(root.path);
      if (!mounted) return;
      setState(() {
        libraryBytes = all;
        audioBytes = audio;
      });
    } on Object catch (e) {
      debugPrint('Could not measure the library: $e');
    }
  }

  static Future<(int, int)> _sizesIn(String path) =>
      Isolate.run(() => _sizesOf(path));

  static (int, int) _sizesOf(String path) {
    final root = Directory(path);
    if (!root.existsSync()) return (0, 0);
    var all = 0;
    var audio = 0;
    for (final e in root.listSync(recursive: true)) {
      if (e is! File) continue;
      final rel = e.path
          .substring(path.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      if (rel.startsWith('thumbs/')) continue;
      final size = e.lengthSync();
      all += size;
      if (isAudioFile(rel)) audio += size;
    }
    return (all, audio);
  }

  @override
  void push(BackupStep step) => setState(() => _steps.add(step));

  @override
  void pop() {
    if (mounted && _steps.isNotEmpty) setState(_steps.removeLast);
  }

  @override
  void home() => setState(_steps.clear);

  @override
  void close() => widget.onClose();

  @override
  void toast(String message) => widget.onToast?.call(message);

  @override
  set busy(bool value) {
    if (mounted) setState(() => _busy = value);
  }

  @override
  Future<void> reload() => reloadAfterRestore(_navigator);

  @override
  void merge(File file, String label) {
    if (!mounted) return;
    BackupPanel.openWith(file, label);
    widget.onOpenMerge?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final step = _steps.lastOrNull;
    return ListenableBuilder(
      // A place's name, in the title, can change with the others.
      listenable: Listenable.merge([BackupPlaces.shared, finder]),
      builder: (context, _) => ReaderDialog(
        title: step?.title(l10n) ?? l10n.backupTitle,
        width: 500,
        onBack: step == null || _busy ? null : pop,
        onClose: _busy ? () {} : widget.onClose,
        children: [
          // Each page keeps what's chosen on it to itself, and is built
          // again when a place changes.
          KeyedSubtree(
            key: ValueKey((_steps.length, step?.page.runtimeType)),
            child:
                step?.page ??
                BackupHomePage(
                  nav: this,
                  tab: _tab,
                  onTab: (i) => setState(() => _tab = i),
                ),
          ),
        ],
      ),
    );
  }
}
