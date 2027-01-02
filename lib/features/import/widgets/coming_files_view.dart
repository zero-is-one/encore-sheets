import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/coming_files.dart';
import '../../../core/own_route.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../cloud/widgets/cloud_dialog.dart';

/// [coming]'s files, in a window that shows how many are here if they take
/// longer than a moment. Its Cancel stops them: null.
Future<List<XFile?>?> waitForFiles(
  BuildContext context,
  ComingFiles coming,
) async {
  final ended = coming.files.then<void>((_) {}, onError: (_) {});
  final moment = Completer<void>();
  final timer = Timer(const Duration(milliseconds: 300), moment.complete);
  await Future.any([ended, moment.future]);
  timer.cancel();
  if (!coming.ended) {
    if (context.mounted) {
      await showCloudDialog<void>(
        context,
        barrierDismissible: false,
        child: ComingFilesView(coming: coming, ended: ended),
      );
    }
    if (!coming.ended) coming.cancel();
  }
  return coming.files;
}

/// How many of [coming] are here. Closes by itself once they [ended].
class ComingFilesView extends StatefulWidget {
  const ComingFilesView({required this.coming, required this.ended, super.key});

  final ComingFiles coming;
  final Future<void> ended;

  @override
  State<ComingFilesView> createState() => _ComingFilesViewState();
}

class _ComingFilesViewState extends State<ComingFilesView> {
  @override
  void initState() {
    super.initState();
    unawaited(_closeWhenFinished());
  }

  Future<void> _closeWhenFinished() async {
    await widget.ended;
    if (mounted) closeOwnRoute(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final total = widget.coming.names.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        CloudDialogTitle(l10n.importComingTitle),
        ValueListenableBuilder(
          valueListenable: widget.coming.done,
          builder: (context, done, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Text(
                l10n.importComingProgress(done, total),
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.textSecondary,
                ),
              ),
              LinearProgressIndicator(
                // Moving until the first is in.
                value: done == 0 ? null : done / total,
                minHeight: 6,
                color: EncoreColors.amber,
                backgroundColor: EncoreColors.fillActive,
              ),
            ],
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: SoftButton(
            label: l10n.commonCancel,
            height: 38,
            radius: 10,
            fontSize: 13,
            horizontal: 14,
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }
}
