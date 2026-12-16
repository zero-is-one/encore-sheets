import '../../../core/storage/app_storage.dart';
import '../../../core/storage/pending_files.dart';
import '../../backup/places/backup_places.dart';
import '../../backup/places/copy_groups.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'tool_kit.dart';

/// Backups for assistants: whether there's a recent one to go back to, and
/// making one (a copy kept until the user deletes it: the copy that's
/// always current would soon hold the assistant's own changes). Tools that
/// change what's already in the library call [guard] first.
abstract final class BackupTools {
  /// A backup this recent is handed back instead of making another.
  static const _reuse = Duration(minutes: 10);

  static final all = [
    McpTool(
      name: 'get_backup_status',
      title: 'Get backup status',
      description:
          'When the library was last backed up, whether there is a recent '
          'copy to go back to, and the places it is backed up to. Check it '
          'before changing scores or setlists.',
      readOnly: true,
      run: (_, _) => status(),
    ),
    McpTool(
      name: 'list_backups',
      title: 'List backups',
      description:
          'The backups in every place the library is backed up to: when '
          'each was made, how many scores it holds, its size, whether it '
          'is the latest, a checkpoint or one the user kept, and where '
          'it is.',
      readOnly: true,
      run: (_, _) => _list(),
    ),
    McpTool(
      name: 'create_backup',
      title: 'Create backup',
      description:
          'Keeps a copy of the whole library (scores, PDFs, setlists, '
          'markings) as it is now in the places it is backed up to, until '
          'the user deletes it. It can be restored from Tools › Backup. '
          'Ask the user first; it can take a minute for a large library.',
      run: (_, by) => _create(by),
    ),
  ];

  static String _name(BackupPlace p) => switch (p.kind) {
    PlaceKind.cloud =>
      BackupPlaces.accountOf(p.where)?.service.name ?? 'disconnected account',
    PlaceKind.device => 'this device',
    PlaceKind.folder => 'folder',
  };

  static bool _recent(DateTime? t) =>
      t != null && DateTime.now().difference(t) < AiStore.backupWindow;

  static Map<String, Object?> status() {
    final backup = BackupPlaces.shared;
    final last = backup.last;
    return {
      'last_backup': last?.toIso8601String(),
      if (last != null) 'hours_ago': DateTime.now().difference(last).inHours,
      'last_kept_copy': backup.lastKept?.toIso8601String(),
      'recent': _recent(backup.lastKept),
      'places': [for (final p in backup.places) _name(p)],
    };
  }

  /// Throws, telling the assistant to ask the user about a backup, unless
  /// there's a recent one or the user has said to go on without
  /// (`skip_backup`, remembered for a while for [by]).
  static void guard(Map<String, Object?> args, AiAssistant by) {
    final last = BackupPlaces.shared.lastKept;
    if (_recent(last)) return;
    if (args.flag('skip_backup')) {
      by.skippedBackupAt = DateTime.now();
      return;
    }
    if (_recent(by.skippedBackupAt)) return;
    throw ToolError(
      'Nothing was changed. '
      '${last == null ? 'There is no copy to go back to from before this change' : 'The last copy kept to go back to is ${DateTime.now().difference(last).inDays} days old'}. '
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
    final finder = CopyFinder(BackupPlaces.shared);
    await finder.look();
    final all = groupCopies(finder.found);
    finder.dispose();
    return {
      'count': all.length,
      'backups': [
        for (final g in all)
          {
            'made': g.copy.made.toIso8601String(),
            'scores': g.copy.scores,
            'megabytes': _megabytes(g.copy.bytes),
            'kind': g.kind.name,
            if (!g.ofThisDevice) 'device': g.copy.deviceName,
            'in': [for (final a in g.at) _name(a.place)],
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
    final backup = BackupPlaces.shared;
    final last = backup.lastKept;
    if (last != null && DateTime.now().difference(last) < _reuse) {
      return {
        'made': false,
        'message':
            'A backup was made ${DateTime.now().difference(last).inMinutes} minutes ago; no need for another.',
        ...status(),
      };
    }
    // One here is enough to go on with: the clouds follow in their own
    // time.
    final at = DateTime.now();
    final near = [
      for (final p in backup.places)
        if (p.kind != PlaceKind.cloud) p.id,
    ];
    final far = [
      for (final id in backup.keepers)
        if (!near.contains(id)) id,
    ];
    final clouds = backup.keepCopy(ids: far, at: at);
    final made = await backup.keepCopy(ids: near, at: at);
    if (made == 0 && await clouds == 0) {
      throw ToolError(
        'No backup was made: none of the places could be reached, or there '
        'are none. Ask the user to look at Tools › Backup.',
      );
    }
    AiStore.shared.report(by, AiActivityKind.backupMade);
    return {'made': true, ...status()};
  }
}
