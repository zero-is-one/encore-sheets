import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/device_name.dart';
import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import 'backup_places.dart';
import 'library_restore.dart';

/// Backups while Encore isn't open, on Android: WorkManager wakes an engine
/// of its own every few hours, when the network allows, and what changed
/// since the last save goes to each place. It reads the library and saves nothing
/// in it ([AppStorage.readOnly]). While the app is in front the app makes
/// its own backups and this does nothing.
abstract final class BackupBackground {
  static const _task = 'encore.backup';
  static const _inFront = 'encore.app-in-front';

  /// WorkManager stops a task after ten minutes: end before, keeping what
  /// was uploaded for the next one.
  static const _longest = Duration(minutes: 8);

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static ReceivePort? _port;
  static AppLifecycleListener? _lifecycle;

  /// What was asked of WorkManager last: whether to wake, and on which
  /// network.
  static (bool, bool)? _asked;

  /// Keeps WorkManager to the settings from now on (called by the app).
  static Future<void> start() async {
    if (!_supported || _lifecycle != null) return;
    _setInFront(true);
    _lifecycle = AppLifecycleListener(
      onResume: () => _setInFront(true),
      onHide: () => _setInFront(false),
      onDetach: () => _setInFront(false),
    );
    try {
      await Workmanager().initialize(backupBackgroundMain);
      BackupPlaces.shared.addListener(_schedule);
      _schedule();
    } on Object catch (e) {
      debugPrint('No background backups: $e');
    }
  }

  static void _setInFront(bool on) {
    _port?.close();
    _port = null;
    IsolateNameServer.removePortNameMapping(_inFront);
    if (!on) return;
    _port = ReceivePort();
    IsolateNameServer.registerPortWithName(_port!.sendPort, _inFront);
  }

  static void _schedule() {
    final cloud = [
      for (final p in BackupPlaces.shared.places)
        if (p.kind == PlaceKind.cloud && !p.paused && !p.manual) p,
    ];
    final want = (cloud.isNotEmpty, cloud.any((p) => p.cellular));
    if (want == _asked) return;
    _asked = want;
    unawaited(_ask(wake: want.$1, cellular: want.$2));
  }

  static Future<void> _ask({required bool wake, required bool cellular}) async {
    try {
      if (!wake) return await Workmanager().cancelByUniqueName(_task);
      await Workmanager().registerPeriodicTask(
        _task,
        _task,
        frequency: const Duration(hours: 6),
        constraints: Constraints(
          networkType: cellular ? NetworkType.connected : NetworkType.unmetered,
          requiresBatteryNotLow: true,
        ),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      );
    } on Object catch (e) {
      debugPrint('Could not schedule background backups: $e');
    }
  }

  static Future<void> _run() async {
    if (IsolateNameServer.lookupPortByName(_inFront) != null) return;
    // Run inside the app's own isolate, all is loaded already (and must
    // not turn read-only).
    if (AppStorage.root == null) {
      AppStorage.readOnly = true;
      await AppStorage.init();
      await Library.load();
      await DeviceName.load();
      LibraryRestore.shared.load();
    }
    final backup = BackupPlaces.shared;
    final limit = Timer(_longest, backup.stop);
    try {
      await backup.saveChanged();
    } finally {
      limit.cancel();
    }
  }
}

/// WorkManager starts an engine of its own here.
@pragma('vm:entry-point')
void backupBackgroundMain() {
  Workmanager().executeTask((_, _) async {
    try {
      await BackupBackground._run();
    } on Object catch (e) {
      debugPrint('Background backup failed: $e');
    }
    // Tried again at the next wake, not at once.
    return true;
  });
}
