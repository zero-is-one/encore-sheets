import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/friendly_error.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/library/pdf_sources.dart';
import '../../../../core/own_route.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../backup/backup_actions.dart';
import '../../../report/problem_messages.dart';
import '../cloud_drive.dart';
import '../cloud_service.dart';
import '../cloud_source.dart';
import '../cloud_thumbnails.dart';
import '../downloaded_files.dart';
import 'cloud_browser_parts.dart';
import 'cloud_dialog.dart';
import 'cloud_entry_row.dart';
import 'cloud_entry_tile.dart';

/// Browses [account]'s folders for files to import. Returns the ticked
/// files, downloaded, or null if cancelled. A big enough window gets a
/// larger dialog with first-page thumbnails; smaller ones a list. [drive]
/// stands in for the account's own (tests). [before] is asked about the
/// ticked files, by name, before they're downloaded: false stays here.
Future<List<XFile>?> browseCloud(
  BuildContext context,
  CloudAccount account, {
  CloudDrive? drive,
  Future<bool> Function(List<XFile> named)? before,
}) {
  final screen = MediaQuery.sizeOf(context);
  final wide = screen.width >= 760 && screen.height >= 640;
  return showCloudDialog<List<XFile>>(
    context,
    maxWidth: wide ? 780 : 480,
    maxHeight: wide ? 720 : 600,
    child: CloudBrowser(
      account: account,
      drive: drive,
      before: before,
      wide: wide,
    ),
  );
}

class CloudBrowser extends StatefulWidget {
  const CloudBrowser({
    required this.account,
    this.drive,
    this.before,
    this.wide = false,
    super.key,
  });

  final CloudAccount account;
  final CloudDrive? drive;
  final Future<bool> Function(List<XFile> named)? before;

  /// Room for the thumbnail grid (and its list toggle).
  final bool wide;

  @override
  State<CloudBrowser> createState() => _CloudBrowserState();
}

class _CloudBrowserState extends State<CloudBrowser> {
  /// Thumbnails or list on big screens, kept while the app runs.
  static bool _grid = true;

  late final Future<CloudDrive> _drive = widget.drive != null
      ? Future.value(widget.drive)
      : CloudDrive.open(widget.account);
  late final _thumbs = CloudThumbnails(_drive);

  /// The folders opened, the last one shown (empty: the top).
  final _path = <CloudEntry>[];
  late Future<List<CloudEntry>> _entries = _load();

  /// Ticked files by id, from any folder.
  final _picked = <String, CloudEntry>{};

  /// The folder each was ticked in, as its source says it.
  final _folders = <String, String>{};

  final _filter = TextEditingController();
  String _query = '';

  /// While downloading: how many are done.
  int? _done;

  /// The file that couldn't be downloaded, and why.
  (CloudEntry, Object)? _failed;

  /// Files downloaded before that, for the next try, by [_version].
  final _fetched = <(String, DateTime?, int?), XFile>{};

  /// [file] as listed: changed in the cloud, it's another.
  static (String, DateTime?, int?) _version(CloudEntry file) =>
      (file.id, file.modified, file.size);

  bool get _busy => _done != null;

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  Future<List<CloudEntry>> _load() async {
    final drive = await _drive;
    final entries = await drive.list(_path.isEmpty ? null : _path.last);
    // Ticked files that changed since are imported as they are now.
    for (final e in entries) {
      if (_picked.containsKey(e.id)) _picked[e.id] = e;
    }
    return entries;
  }

  void _show(void Function() change) => setState(() {
    change();
    _filter.clear();
    _query = '';
    _entries = _load();
  });

  void _open(CloudEntry folder) => _show(() => _path.add(folder));

  void _goTo(int depth) => _show(() => _path.removeRange(depth, _path.length));

  void _refresh() => setState(() {
    _thumbs.retryFailed();
    _entries = _load();
  });

  String get _here => _path.map((f) => f.name).join(' › ');

  void _toggle(CloudEntry file) => setState(() {
    _folders[file.id] = _here;
    if (_picked.remove(file.id) == null) _picked[file.id] = file;
  });

  /// Ticks every file shown, or unticks them all if they all are.
  void _toggleAll(List<CloudEntry> files) => setState(() {
    final all = files.every((f) => _picked.containsKey(f.id));
    for (final f in files) {
      all ? _picked.remove(f.id) : _picked[f.id] = f;
      _folders[f.id] = _here;
    }
  });

  /// [file] without what's in it.
  XFile _named(CloudEntry file) {
    final named = cloudFile(file.name, Uint8List(0));
    fileSources[named] = cloudSource(
      widget.account,
      file,
      folder: _folders[file.id] ?? '',
    );
    return named;
  }

  Future<void> _import() async {
    final files = _picked.values.toList();
    // Closed, also while it's still fading away: nothing more to download.
    final route = ModalRoute.of(context);
    bool closing() => !(route?.isActive ?? true);
    if (widget.before case final before?) {
      final go = await before([for (final f in files) _named(f)]);
      if (!go || !mounted || closing()) return;
    }
    setState(() {
      _done = 0;
      _failed = null;
    });
    final wanted = {for (final f in files) _version(f)};
    _fetched.removeWhere((version, _) => !wanted.contains(version));
    final out = <XFile>[];
    for (final f in files) {
      try {
        final file = _fetched[_version(f)] ??= await DownloadedFiles.shared
            .keep(f.name, await _thumbs.download(f));
        if (!mounted || closing()) return;
        fileSources[file] = cloudSource(
          widget.account,
          f,
          folder: _folders[f.id] ?? '',
        );
        out.add(file);
        setState(() => _done = out.length);
      } on Object catch (e) {
        if (!mounted || closing()) return;
        return setState(() {
          _done = null;
          _failed = (f, e);
        });
      }
    }
    if (mounted) closeOwnRoute(context, out);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        if (_path.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: CloudBreadcrumbs(
              top: widget.account.service.label(l10n),
              path: _path,
              onGo: _busy ? null : _goTo,
            ),
          ),
        const SizedBox(height: 8),
        CloudFilterField(
          controller: _filter,
          onChanged: (q) => setState(() => _query = q.trim().toLowerCase()),
        ),
        const SizedBox(height: 4),
        Flexible(
          child: FutureBuilder<List<CloudEntry>>(
            future: _entries,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const CloudCentered(CloudSpinner());
              }
              if (snap.hasError) return _problem(snap.error!);
              return _body(snap.data ?? const []);
            },
          ),
        ),
        const SizedBox(height: 10),
        if (_failed case (final f, final e)?) ...[
          CloudErrorText(
            l10n.cloudBrowseFileFailed(f.name, cloudErrorText(l10n, e)),
          ),
          ReportLink('downloading from a cloud service', e),
          const SizedBox(height: 8),
        ],
        _footer(),
      ],
    );
  }

  Widget _header() {
    final l10n = context.l10n;
    final account = widget.account;
    return Row(
      spacing: 4,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CloudDialogTitle(account.service.label(l10n)),
              Text(
                account.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.caption,
                  color: EncoreColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
        if (widget.wide) ...[
          CloudIconButton(
            icon: TablerIcons.layout_grid,
            tooltip: l10n.cloudBrowseGrid,
            active: _grid,
            onTap: () => setState(() => _grid = true),
          ),
          CloudIconButton(
            icon: TablerIcons.list,
            tooltip: l10n.cloudBrowseList,
            active: !_grid,
            onTap: () => setState(() => _grid = false),
          ),
          const SizedBox(width: 4),
        ],
        CloudIconButton(
          icon: TablerIcons.refresh,
          tooltip: l10n.cloudBrowseRefresh,
          onTap: _busy ? null : _refresh,
        ),
      ],
    );
  }

  Widget _body(List<CloudEntry> all) {
    final l10n = context.l10n;
    if (all.isEmpty) return CloudCentered(CloudMuted(l10n.cloudBrowseEmpty));
    final shown = _query.isEmpty
        ? all
        : all.where((e) => e.name.toLowerCase().contains(_query)).toList();
    if (shown.isEmpty) {
      return CloudCentered(CloudMuted(l10n.cloudBrowseNoMatch(_filter.text)));
    }
    final folders = shown.where((e) => e.folder).toList();
    final files = shown.where((e) => !e.folder).toList();
    final allTicked = files.every((f) => _picked.containsKey(f.id));
    final grid = widget.wide && _grid;
    return CustomScrollView(
      shrinkWrap: true,
      slivers: [
        if (folders.isNotEmpty) ...[
          _heading(CloudSectionHeading(l10n.cloudBrowseFolders)),
          if (grid)
            SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisExtent: 48,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: folders.length,
              itemBuilder: (context, i) => CloudFolderTile(
                key: ValueKey(folders[i].id),
                entry: folders[i],
                onTap: _busy ? null : () => _open(folders[i]),
              ),
            )
          else
            _rows(folders),
        ],
        if (files.isNotEmpty) ...[
          _heading(
            CloudSectionHeading(
              l10n.cloudBrowseFiles,
              action: allTicked
                  ? l10n.cloudBrowseSelectNone
                  : l10n.cloudBrowseSelectAll,
              onAction: _busy ? null : () => _toggleAll(files),
            ),
          ),
          if (grid)
            SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 150,
                childAspectRatio: 0.54,
                crossAxisSpacing: 6,
              ),
              itemCount: files.length,
              itemBuilder: (context, i) => CloudFileTile(
                key: ValueKey(files[i].id),
                entry: files[i],
                thumbnails: _thumbs,
                selected: _picked.containsKey(files[i].id),
                onTap: _busy ? null : () => _toggle(files[i]),
              ),
            )
          else
            _rows(files),
        ],
      ],
    );
  }

  Widget _heading(Widget child) => SliverToBoxAdapter(child: child);

  Widget _rows(List<CloudEntry> entries) => SliverList.builder(
    itemCount: entries.length,
    itemBuilder: (context, i) {
      final e = entries[i];
      return CloudEntryRow(
        key: ValueKey(e.id),
        entry: e,
        selected: _picked.containsKey(e.id),
        onTap: _busy
            ? null
            : e.folder
            ? () => _open(e)
            : () => _toggle(e),
      );
    },
  );

  Widget _footer() {
    final l10n = context.l10n;
    final count = _picked.length;
    final bytes = _picked.values.fold<int>(0, (s, f) => s + (f.size ?? 0));
    final muted = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textTertiary,
    );
    final Widget info;
    if (_busy) {
      info = Text(
        l10n.cloudBrowseDownloading((_done! + 1).clamp(1, count), count),
        style: muted,
      );
    } else if (count == 0) {
      info = Text(l10n.cloudBrowseHint, style: muted);
    } else {
      info = Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          Text(
            l10n.cloudBrowseSelected(
              count,
              formatBytes(bytes, l10n.localeName),
            ),
            style: muted,
          ),
          Tap(
            onTap: () => setState(_picked.clear),
            radius: 6,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                l10n.commonClear,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  weight: FontWeight.w500,
                  color: EncoreColors.amber,
                ),
              ),
            ),
          ),
        ],
      );
    }
    return Row(
      spacing: 8,
      children: [
        Expanded(child: info),
        SoftButton(
          label: l10n.commonCancel,
          height: 38,
          radius: 10,
          fontSize: 13,
          horizontal: 14,
          onTap: () => Navigator.of(context).pop(),
        ),
        AmberButton(
          label: l10n.cloudBrowseImport(count),
          icon: TablerIcons.download,
          height: 38,
          radius: 10,
          fontSize: 13,
          horizontal: 14,
          onTap: count == 0 || _busy ? null : _import,
        ),
      ],
    );
  }

  Widget _problem(Object e) => CloudCentered(
    Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        CloudErrorText(cloudErrorText(context.l10n, e)),
        if (isUnexpected(e)) ReportLink('listing a cloud folder', e),
        SoftButton(
          label: context.l10n.commonRetry,
          icon: TablerIcons.refresh,
          height: 36,
          radius: 10,
          fontSize: 13,
          horizontal: 12,
          onTap: _refresh,
        ),
      ],
    ),
  );
}
