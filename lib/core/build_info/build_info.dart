import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Which code this copy of the app runs: the dev slot, branch and commit it
/// was loaded from, and when. Shown by the debug build badge and in
/// Settings › More › Advanced options, so it's clear which checkout is on a
/// shared test tablet.
///
/// `tool/tablet.ps1` passes the launch values as `--dart-define`s. A hot
/// reload keeps those, so its watcher sends fresh values after every reload
/// through the `ext.encore.buildInfo` service extension
/// ([registerBuildInfoExtension]). Builds made without the script (release,
/// a plain `flutter run`) have none: [known] is false.
@immutable
class BuildInfo {
  const BuildInfo({
    this.slot = '',
    this.branch = '',
    this.commit = '',
    this.dirty = false,
    this.worktree = '',
    this.loadedAt,
    this.kind = '',
    this.color,
  });

  /// The values `tool/tablet.ps1` passed when it built or launched the app.
  factory BuildInfo.fromEnvironment() => BuildInfo.fromValues(const {
    'slot': String.fromEnvironment('ENCORE_BUILD_SLOT'),
    'branch': String.fromEnvironment('ENCORE_BUILD_BRANCH'),
    'commit': String.fromEnvironment('ENCORE_BUILD_COMMIT'),
    'dirty': String.fromEnvironment('ENCORE_BUILD_DIRTY'),
    'worktree': String.fromEnvironment('ENCORE_BUILD_WORKTREE'),
    'loadedAt': String.fromEnvironment('ENCORE_BUILD_LOADEDAT'),
    'kind': String.fromEnvironment('ENCORE_BUILD_KIND'),
    'color': String.fromEnvironment('ENCORE_BUILD_COLOR'),
  });

  /// From string values, as dart-defines and service extension params come.
  factory BuildInfo.fromValues(Map<String, String> v) => BuildInfo(
    slot: v['slot'] ?? '',
    branch: v['branch'] ?? '',
    commit: v['commit'] ?? '',
    dirty: v['dirty'] == 'true',
    worktree: v['worktree'] ?? '',
    loadedAt: DateTime.tryParse(v['loadedAt'] ?? '')?.toLocal(),
    kind: v['kind'] ?? '',
    color: _parseColor(v['color']),
  );

  final String slot;
  final String branch;
  final String commit;

  /// The checkout had uncommitted changes when this code was loaded.
  final bool dirty;

  /// The checkout's folder name.
  final String worktree;
  final DateTime? loadedAt;

  /// How the code got here: install, launch, reload or restart.
  final String kind;

  /// The slot's colour, as on the launcher icon's band.
  final Color? color;

  bool get known => commit.isNotEmpty;

  /// The commit, marked when uncommitted changes were loaded too.
  String get commitLabel => dirty ? '$commit+changes' : commit;

  /// For diagnostics and the clipboard: one fact per line.
  String describe() => [
    if (slot.isNotEmpty) 'Slot: $slot',
    if (branch.isNotEmpty) 'Branch: $branch',
    if (commit.isNotEmpty) 'Commit: $commitLabel',
    if (worktree.isNotEmpty) 'Checkout: $worktree',
    if (loadedAt case final t?) 'Loaded: ${t.toIso8601String()} ($kind)',
  ].join('\n');

  static Color? _parseColor(String? hex) {
    final m = RegExp(r'^#([0-9A-Fa-f]{6})$').firstMatch(hex ?? '');
    return m == null ? null : Color(0xFF000000 | int.parse(m[1]!, radix: 16));
  }
}

/// What the app runs now; updated by the watcher after each hot reload.
final buildInfo = ValueNotifier<BuildInfo>(BuildInfo.fromEnvironment());

/// Lets `tool/tablet.ps1 -Watch` tell the app what it now runs. Debug and
/// profile builds only (release builds have no service extensions). Call it
/// first thing in `main()`, so it's there soon after a hot restart.
void registerBuildInfoExtension() {
  if (kReleaseMode) return;
  try {
    developer.registerExtension('ext.encore.buildInfo', (_, params) async {
      buildInfo.value = BuildInfo.fromValues(params);
      return developer.ServiceExtensionResponse.result('{}');
    });
  } on ArgumentError {
    // Already registered in this isolate.
  }
}
