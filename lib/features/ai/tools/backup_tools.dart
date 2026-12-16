import 'dart:io';

import '../../../core/storage/app_storage.dart';
import '../../../core/storage/auto_backup.dart';
import '../../../core/storage/backup.dart';
import '../../../core/storage/pending_files.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'tool_kit.dart';

/// Backups for assistants: whether there's a recent one, and making one
/// (a full backup into the backups folder, like an automatic one but kept
/// until the user deletes it). Tools that change what's already in the
/// library call [guard] first.
abstract final class BackupTools {
  /// A backup this recent is handed back instead of making another.
  static const _reuse = Duration(minutes: 10);

  static final all = [
    McpTool(
      name: 'get_backup_status',
      title: 'Get backup status',
      description:
          'When the library was last backed up, and whether automatic '
          'backups are on. Check it before changing scores or setlists.',
      readOnly: true,
      run: (_, _) => status(),
    ),
    McpTool(
      name: 'list_backups',
      title: 'List backups',
      description:
          'The backups in the backups folder on this device, newest '
          'first: when each was made, its size, and whether it was '
          'automatic.',
      readOnly: true,
      run: (_, _) => _list(),
    ),
    McpTool(
      name: 'create_backup',
      title: 'Create backup',
      description:
          'Backs up the whole library (scores, PDFs, setlists, markings) '
          'into the backups folder on this device, where the user can '
          'restore it from Settings › Backup. Ask the user first; it can '
          'take a minute for a large library.',
      run: (_, by) => _create(by),
    ),
  ];

  static ({DateTime at, int bytes, bool full})? get _last => Backups.last;

  static bool _recent(DateTime? t) =>
      t != null && DateTime.now().difference(t) < AiStore.backupWindow;

  static Map<String, Object?> status() {
    final last = _last;
    final auto = AutoBackup.shared;
    return {
      'last_backup': last?.at.toIso8601String(),
      if (last != null) 'hours_ago': DateTime.now().difference(last.at).inHours,
      'recent': _recent(last?.at),
      'automatic_backups': auto.on ? auto.every.name : 'off',
    };
  }

  /// Throws, telling the assistant to ask the user about a backup, unless
  /// there's a recent one or the user has said to go on without
  /// (`skip_backup`, remembered for a while for [by]).
  static void guard(Map<String, Object?> args, AiAssistant by) {
    if (_recent(_last?.at)) return;
    if (args.flag('skip_backup')) {
      by.skippedBackupAt = DateTime.now();
      return;
    }
    if (_recent(by.skippedBackupAt)) return;
    final last = _last;
    throw ToolError(
      'Nothing was changed. '
      '${last == null ? 'This library has never been backed up' : 'The last backup was ${DateTime.now().difference(last.at).inDays} days ago'}. '
      'Ask the user whether to back up first. If yes, call create_backup '
      'and then repeat this call. If they would rather not, repeat this '
      'call with skip_backup: true.',
    );
  }

  static double _megabytes(int bytes) =>
      (bytes / 1024 / 1024 * 10).round() / 10;

  static Future<Map<String, Object?>> _list() async {
    if (AppStorage.root == null) {
      throw ToolError('Backups aren’t available here');
    }
    final all = await AutoBackup.shared.list();
    return {
      'count': all.length,
      'backups': [
        for (final b in all)
          {
            'file': b.file.uri.pathSegments.last,
            'made': b.made.toIso8601String(),
            'megabytes': _megabytes(b.bytes),
            'automatic': b.automatic,
          },
      ],
      ...status(),
    };
  }

  static Future<Map<String, Object?>> _create(AiAssistant by) async {
    if (AppStorage.root == null) {
      throw ToolError('Backups aren’t available here');
    }
    if (PendingFiles.shared.isNotEmpty) {
      throw ToolError(
        'No backup was made: the library is being restored from the cloud, '
        'and some of its PDFs are still downloading. Try again later.',
      );
    }
    final last = _last;
    if (last != null && DateTime.now().difference(last.at) < _reuse) {
      return {
        'made': false,
        'message':
            'A backup was made ${DateTime.now().difference(last.at).inMinutes} minutes ago; no need for another.',
        ...status(),
      };
    }
    final auto = AutoBackup.shared;
    final dir = await auto.folder();
    await dir.create(recursive: true);
    final name = AutoBackup.fileName(DateTime.now());
    final bytes = await Backups.writeFull(
      File('${dir.path}${Platform.pathSeparator}$name'),
      settings: auto.settings,
      bindings: auto.bindings,
    );
    AiStore.shared.report(by, AiActivityKind.backupMade);
    return {
      'made': true,
      'file': name,
      'megabytes': _megabytes(bytes),
      ...status(),
    };
  }
}
