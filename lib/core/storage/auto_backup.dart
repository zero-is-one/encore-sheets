import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../library/library.dart';
import 'app_storage.dart';
import 'backup.dart';
import 'pending_files.dart';

/// How often automatic backups are made.
enum BackupEvery {
  day,
  week,
  month;

  /// When a backup is next due after one at [last]; now if there's none.
  DateTime after(DateTime? last) {
    if (last == null) return DateTime.now();
    return switch (this) {
      day => DateTime(last.year, last.month, last.day + 1),
      week => DateTime(last.year, last.month, last.day + 7),
      month => DateTime(last.year, last.month + 1, last.day),
    };
  }
}

/// A backup file in the backups folder: when it was made, its size, and
/// whether an automatic backup made it (only those are deleted when there
/// are more than [AutoBackup.keep]).
typedef SavedBackup = ({File file, DateTime made, int bytes, bool automatic});

/// Automatic full backups: on (the default) or off, how often, how many to keep, and
/// whether app settings and pedal and MIDI bindings go in (which every
/// backup uses, manual and automatic). Its settings
/// live beside the library folder, not in it, so restoring a backup never
/// changes them. A backup is made when one is due and the app is open:
/// at launch, and every half hour while it stays open.
class AutoBackup extends ChangeNotifier {
  AutoBackup._();

  static final shared = AutoBackup._();

  static const maxKeep = 20;
  static const _prefix = 'Encore backup ';
  static const _automaticTag = ' (automatic)';

  bool _on = true;
  BackupEvery _every = BackupEvery.week;
  int _keep = 3;
  bool _settings = true;
  bool _bindings = true;
  String? _folder;
  DateTime? _lastAutomatic;
  bool _running = false;
  Object? _error;
  Directory? _defaultFolder;
  Timer? _timer;

  bool get on => _on;
  BackupEvery get every => _every;
  int get keep => _keep;

  /// Whether backups (manual and automatic) hold the app settings.
  bool get settings => _settings;

  /// Whether backups (manual and automatic) hold the pedal and MIDI
  /// bindings.
  bool get bindings => _bindings;

  /// When the last automatic backup was made; null before the first.
  DateTime? get lastAutomatic => _lastAutomatic;

  /// An automatic backup is being made now.
  bool get running => _running;

  /// Why the last automatic backup failed; null when it worked.
  Object? get error => _error;

  /// Whether another folder can be chosen. (Tablets and the sandboxed
  /// macOS app keep backups in the app's own folder.)
  static bool get canChooseFolder => Platform.isWindows || Platform.isLinux;

  File? get _file {
    final root = AppStorage.root;
    if (root == null) return null;
    return File('${root.parent.path}${Platform.pathSeparator}backups.json');
  }

  /// Reads the settings saved on this device.
  void load() {
    final f = _file;
    if (f == null || !f.existsSync()) return;
    try {
      final j = (jsonDecode(f.readAsStringSync()) as Map)
          .cast<String, Object?>();
      _on = j['on'] != false;
      _every = BackupEvery.values.asNameMap()[j['every']] ?? BackupEvery.week;
      _keep = ((j['keep'] as num?)?.toInt() ?? 3).clamp(1, maxKeep);
      _settings = j['settings'] != false;
      _bindings = j['bindings'] != false;
      _folder = j['folder'] as String?;
      _lastAutomatic = DateTime.tryParse(j['lastAutomatic'] as String? ?? '');
    } on Object catch (e) {
      debugPrint('Could not read backups.json: $e');
    }
  }

  void _save() {
    notifyListeners();
    final f = _file;
    if (f == null) return;
    try {
      f.writeAsStringSync(
        jsonEncode({
          'on': _on,
          'every': _every.name,
          'keep': _keep,
          'settings': _settings,
          'bindings': _bindings,
          'folder': ?_folder,
          if (_lastAutomatic case final t?)
            'lastAutomatic': t.toIso8601String(),
        }),
      );
    } on Object catch (e) {
      debugPrint('Could not save backups.json: $e');
    }
  }

  set on(bool value) {
    _on = value;
    _error = null;
    _save();
    if (value) unawaited(runIfDue());
  }

  set every(BackupEvery value) {
    _every = value;
    _save();
  }

  /// How many automatic backups to keep. Lowering it deletes nothing
  /// until the next automatic backup.
  set keep(int value) {
    _keep = value.clamp(1, maxKeep);
    _save();
  }

  set settings(bool value) {
    _settings = value;
    _save();
  }

  set bindings(bool value) {
    _bindings = value;
    _save();
  }

  /// Keeps backups in [path], or back in the default folder when null.
  set folderPath(String? path) {
    _folder = path;
    _save();
  }

  /// Where backups are kept: the chosen folder, else Documents › Encore
  /// Backups on a computer, the app's Backups folder on a tablet (in the
  /// Files app on iPad, in Android › data on Android).
  Future<Directory> folder() async {
    if (_folder case final f?) return Directory(f);
    return _defaultFolder ??= await _defaultDir();
  }

  static Future<Directory> _defaultDir() async {
    final sep = Platform.pathSeparator;
    if (Platform.isAndroid) {
      final base =
          await getExternalStorageDirectory() ??
          await getApplicationSupportDirectory();
      return Directory('${base.path}${sep}Backups');
    }
    final docs = await getApplicationDocumentsDirectory();
    if (Platform.isIOS) return Directory('${docs.path}${sep}Backups');
    return Directory('${docs.path}${sep}Encore Backups');
  }

  /// When the next automatic backup is due: the day after the last one, a
  /// week or a month after it, or now if there's none yet. Null when off.
  DateTime? get nextDue => _on ? _every.after(_lastAutomatic) : null;

  /// The backups in the folder, newest first.
  Future<List<SavedBackup>> list() async {
    final dir = await folder();
    if (!dir.existsSync()) return const [];
    final out = <SavedBackup>[];
    for (final e in dir.listSync()) {
      final name = e.uri.pathSegments.last;
      if (e is! File || !name.startsWith(_prefix) || !name.endsWith('.zip')) {
        continue;
      }
      final stat = e.statSync();
      out.add((
        file: e,
        made: stat.modified,
        bytes: stat.size,
        automatic: name.contains(_automaticTag),
      ));
    }
    out.sort((a, b) => b.made.compareTo(a.made));
    return out;
  }

  /// A file name for a backup made at [t]: "Encore backup 2026-12-07
  /// 21.04.zip", tagged when automatic.
  static String fileName(DateTime t, {bool automatic = false}) {
    String two(int n) => n.toString().padLeft(2, '0');
    final day = '${t.year}-${two(t.month)}-${two(t.day)}';
    final time = '${two(t.hour)}.${two(t.minute)}';
    return '$_prefix$day $time${automatic ? _automaticTag : ''}.zip';
  }

  /// Makes an automatic backup if one is due.
  Future<void> runIfDue() async {
    final due = nextDue;
    if (due == null || _running || AppStorage.root == null) return;
    if (DateTime.now().isBefore(due)) return;
    // Nothing to back up yet, or everything was deleted: keep what's there.
    if (Library.shared.scores.isEmpty) return;
    // Files are still downloading from a restore: it would lack them.
    if (PendingFiles.shared.isNotEmpty) return;
    await _run();
  }

  Future<void> _run() async {
    _running = true;
    _error = null;
    notifyListeners();
    try {
      final dir = await folder();
      await dir.create(recursive: true);
      final made = DateTime.now();
      await Backups.writeFull(
        File(
          '${dir.path}${Platform.pathSeparator}'
          '${fileName(made, automatic: true)}',
        ),
        settings: _settings,
        bindings: _bindings,
      );
      _lastAutomatic = made;
      final automatic = (await list()).where((b) => b.automatic);
      for (final old in automatic.skip(_keep)) {
        try {
          old.file.deleteSync();
        } on Object catch (e) {
          debugPrint('Could not delete ${old.file.path}: $e');
        }
      }
    } on Object catch (e) {
      _error = e;
    } finally {
      _running = false;
      _save();
    }
  }

  /// Loads the settings, makes a backup if one is due a minute after
  /// launch (so opening the app goes first), and checks again every half
  /// hour.
  Future<void> start() async {
    load();
    _timer ??= Timer.periodic(
      const Duration(minutes: 30),
      (_) => unawaited(runIfDue()),
    );
    _launch ??= Timer(_afterLaunch, () => unawaited(runIfDue()));
  }

  static const _afterLaunch = Duration(seconds: 60);
  Timer? _launch;

  /// Forgets everything (tests).
  @visibleForTesting
  void reset() {
    _timer?.cancel();
    _timer = null;
    _launch?.cancel();
    _launch = null;
    _on = true;
    _every = BackupEvery.week;
    _keep = 3;
    _settings = true;
    _bindings = true;
    _folder = null;
    _lastAutomatic = null;
    _running = false;
    _error = null;
    _defaultFolder = null;
  }
}
