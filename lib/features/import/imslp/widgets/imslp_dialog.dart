import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/storage/app_storage.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../cloud/widgets/cloud_browser_parts.dart';
import '../../cloud/widgets/cloud_dialog.dart';
import '../imslp_api.dart';
import '../imslp_models.dart';
import 'imslp_confirm_step.dart';
import 'imslp_download_view.dart';
import 'imslp_search_step.dart';
import 'imslp_work_step.dart';

/// A PDF from IMSLP and the details its score gets.
class ImslpPick {
  const ImslpPick({
    required this.pdf,
    required this.fileName,
    required this.title,
    required this.composer,
    required this.key,
    required this.period,
    required this.tags,
  });

  final Uint8List pdf;
  final String fileName;
  final String title;
  final String composer;
  final String key;
  final String period;
  final List<String> tags;
}

/// Fetches IMSLP file `index` and hands its bytes to `onPdf`: a web view
/// of IMSLP's download page (tests stand in their own).
typedef ImslpDownloader = Widget Function(
  int index,
  ValueChanged<Uint8List> onPdf,
);

Widget _webDownload(int index, ValueChanged<Uint8List> onPdf) =>
    ImslpDownloadView(index: index, onPdf: onPdf);

/// The IMSLP popup: search, open a work, pick one of its PDFs, check the
/// details, download. Null when closed before the PDF arrived.
Future<ImslpPick?> browseImslp(
  BuildContext context, {
  ImslpApi? api,
  ImslpDownloader download = _webDownload,
}) => showCloudDialog<ImslpPick>(
  context,
  maxWidth: 560,
  maxHeight: 720,
  child: SizedBox.expand(
    child: ImslpBrowser(api: api ?? HttpImslpApi(), download: download),
  ),
);

enum _Step { search, work, confirm, download }

class ImslpBrowser extends StatefulWidget {
  const ImslpBrowser({required this.api, required this.download, super.key});

  final ImslpApi api;
  final ImslpDownloader download;

  @override
  State<ImslpBrowser> createState() => _ImslpBrowserState();
}

class _ImslpBrowserState extends State<ImslpBrowser> {
  static const _doc = 'imslp';
  static const _keep = 6;

  final _query = TextEditingController();
  Timer? _pause;
  String _searched = '';
  Future<List<ImslpHit>>? _results;
  late final List<String> _recent = [
    for (final q in AppStorage.read(_doc)?['recent'] as List? ?? const [])
      if (q is String) q,
  ];

  _Step _step = _Step.search;
  ImslpHit? _hit;
  Future<ImslpWork>? _work;
  ImslpFileKind _kind = ImslpFileKind.score;
  ImslpWork? _loaded;
  ImslpFile? _file;
  ImslpDetails? _details;

  @override
  void initState() {
    super.initState();
    _query.addListener(_typed);
  }

  @override
  void dispose() {
    _pause?.cancel();
    _query.dispose();
    _details?.dispose();
    super.dispose();
  }

  /// Searches once typing pauses.
  void _typed() {
    _pause?.cancel();
    final q = _query.text.trim();
    if (q == _searched) return;
    _pause = Timer(const Duration(milliseconds: 450), () => _search(q));
  }

  void _search(String query) {
    _pause?.cancel();
    final q = query.trim();
    _searched = q;
    if (_query.text.trim() != q) _query.text = q;
    final results = q.length < 2 ? null : widget.api.search(q);
    // The results list shows a failure; it isn't one to report.
    results?.ignore();
    setState(() {
      _results = results;
    });
  }

  /// Puts [query] first among the recent searches.
  void _remember(String query) {
    if (query.length < 2) return;
    _recent
      ..remove(query)
      ..insert(0, query);
    if (_recent.length > _keep) _recent.removeRange(_keep, _recent.length);
    AppStorage.write(_doc, {'recent': _recent});
  }

  void _open(ImslpHit hit) {
    _remember(_searched);
    final work = widget.api.work(hit.page).then((w) {
      if (mounted) {
        setState(() {
          _loaded = w;
          _kind = ImslpFileKind.values.firstWhere(
            (k) => w.filesOf(k).isNotEmpty,
            orElse: () => ImslpFileKind.score,
          );
        });
      }
      return w;
    })..ignore();
    setState(() {
      _hit = hit;
      _loaded = null;
      _step = _Step.work;
      _work = work;
    });
  }

  void _pick(ImslpFile file) {
    final work = _loaded;
    if (work == null) return;
    _details?.dispose();
    setState(() {
      _file = file;
      _details = ImslpDetails.of(work, file, context.l10n);
      _step = _Step.confirm;
    });
  }

  void _back() => setState(() {
    _step = switch (_step) {
      _Step.download => _Step.confirm,
      _Step.confirm => _Step.work,
      _ => _Step.search,
    };
  });

  void _downloaded(Uint8List pdf) {
    final d = _details!;
    final title = d.title.text.trim();
    Navigator.of(context).pop(
      ImslpPick(
        pdf: pdf,
        fileName: 'IMSLP${_file!.index}.pdf',
        title: title.isEmpty ? _loaded!.fullTitle : title,
        composer: d.composer.text.trim(),
        key: d.key.text.trim(),
        period: d.period.text.trim(),
        tags: List.of(d.tags),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _header(context),
      const SizedBox(height: 10),
      Expanded(child: _body()),
      if (_step == _Step.confirm) ...[
        const SizedBox(height: 12),
        _footer(context),
      ],
    ],
  );

  Widget _header(BuildContext context) {
    final l10n = context.l10n;
    final title = switch (_step) {
      _Step.search => l10n.imslpTitle,
      _Step.work => _loaded?.fullTitle ?? _hit?.title ?? '',
      _Step.confirm => l10n.imslpImportTitle,
      _Step.download => l10n.imslpDownloadTitle,
    };
    return Row(
      spacing: 6,
      children: [
        if (_step == _Step.search)
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: EncoreColors.fillRaised,
              borderRadius: BorderRadius.circular(8),
            ),
            child: AppIcon(
              TablerIcons.world_search,
              size: 14,
              color: EncoreColors.textPrimary,
            ),
          )
        else
          CloudIconButton(
            icon: TablerIcons.arrow_left,
            tooltip: l10n.commonBack,
            onTap: _back,
          ),
        const SizedBox(width: 2),
        Expanded(child: CloudDialogTitle(title)),
        CloudIconButton(
          icon: TablerIcons.x,
          tooltip: l10n.commonClose,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _body() => switch (_step) {
    _Step.search => ImslpSearchStep(
      controller: _query,
      results: _results,
      recent: _recent,
      onSearch: _search,
      onOpen: _open,
      onRetry: () => _search(_searched),
    ),
    _Step.work => FutureBuilder<ImslpWork>(
      future: _work,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const CloudCentered(CloudSpinner());
        }
        if (snap.hasError) {
          return ImslpProblem(error: snap.error!, onRetry: () => _open(_hit!));
        }
        return ImslpWorkStep(
          work: snap.data!,
          kind: _kind,
          onKind: (k) => setState(() => _kind = k),
          onFile: _pick,
          onOpen: _open,
        );
      },
    ),
    _Step.confirm => ImslpConfirmStep(file: _file!, details: _details!),
    _Step.download => widget.download(_file!.index, _downloaded),
  };

  Widget _footer(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      spacing: 8,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        SoftButton(
          label: l10n.commonBack,
          height: 38,
          radius: 10,
          fontSize: 13,
          horizontal: 14,
          onTap: _back,
        ),
        AmberButton(
          label: l10n.imslpImport,
          icon: TablerIcons.download,
          height: 38,
          radius: 10,
          fontSize: 13,
          horizontal: 14,
          onTap: () => setState(() => _step = _Step.download),
        ),
      ],
    );
  }
}
