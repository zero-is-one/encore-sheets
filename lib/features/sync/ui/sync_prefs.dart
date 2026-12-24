import 'package:material_ui/material_ui.dart';

import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../model/sync_options.dart';

/// How this device takes part in a device sync.
enum DeviceRole { host, join }

/// How devices connect.
enum DeviceTransport { wifi, bluetooth }

/// A cloud folder chosen for sync: the account, and the folder's path
/// ([id]: where the service finds it, for services that address folders by
/// id).
class FolderChoice {
  const FolderChoice({required this.account, required this.path, this.id = ''});

  factory FolderChoice.fromJson(Map<String, Object?> j) => FolderChoice(
    account: j['account'] as String? ?? '',
    path: j['path'] as String? ?? '',
    id: j['id'] as String? ?? '',
  );

  final String account;
  final String path;
  final String id;

  Map<String, Object?> toJson() => {
    'account': account,
    'path': path,
    if (id.isNotEmpty) 'id': id,
  };
}

/// What the sync screen remembers (`sync_options.json`): each mode's
/// options, saved as soon as they change; the device role and transport;
/// the last address typed; and the cloud folder chosen.
class SyncPrefs extends ChangeNotifier {
  SyncPrefs._() {
    final j = AppStorage.read(_doc) ?? const {};
    for (final m in SyncMode.values) {
      final o = (j[m.name] as Map?)?.cast<String, Object?>();
      _options[m] = o == null
          ? SyncRules.defaults(m)
          : SyncOptions.fromJson(o, base: SyncRules.defaults(m));
    }
    role = DeviceRole.values.asNameMap()[j['role']] ?? DeviceRole.join;
    transport =
        DeviceTransport.values.asNameMap()[j['transport']] ??
        DeviceTransport.wifi;
    lastAddress = j['address'] as String? ?? '';
    hintSeen = j['hintSeen'] == true;
    mode = SyncMode.values.asNameMap()[j['mode']] ?? SyncMode.device;
    // Once there was one for each library shown ('': all of them).
    final folders = (j['folders'] as Map?) ?? const {};
    final chosen =
        folders[''] ??
        folders[Library.shared.current] ??
        folders.values.firstOrNull;
    if (chosen is Map) {
      _folder = FolderChoice.fromJson(chosen.cast());
      // Whichever library is shown next time.
      if (!folders.containsKey('')) _save();
    }
  }

  /// Reads `sync_options.json` afresh (tests; the app uses [shared]).
  @visibleForTesting
  factory SyncPrefs.load() => SyncPrefs._();

  static final shared = SyncPrefs._();
  static const _doc = 'sync_options';

  final Map<SyncMode, SyncOptions> _options = {};
  FolderChoice? _folder;

  late SyncMode mode;
  late DeviceRole role;
  late DeviceTransport transport;
  late String lastAddress;

  /// The lanes' explanation was dismissed (or a sync was run).
  late bool hintSeen;

  SyncOptions options(SyncMode m) => _options[m]!;

  void setOptions(SyncMode m, SyncOptions o) {
    _options[m] = o;
    _save();
  }

  /// The cloud folder chosen on this device: a sync covers every library.
  FolderChoice? get folder => _folder;

  set folder(FolderChoice? f) {
    _folder = f;
    _save();
  }

  void update(VoidCallback change) {
    change();
    _save();
  }

  void _save() {
    AppStorage.write(_doc, {
      for (final e in _options.entries) e.key.name: e.value.toJson(),
      'role': role.name,
      'transport': transport.name,
      'address': lastAddress,
      'hintSeen': hintSeen,
      'mode': mode.name,
      'folders': {'': ?_folder?.toJson()},
    });
    notifyListeners();
  }
}
