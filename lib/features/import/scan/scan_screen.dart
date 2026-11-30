import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../pages/widgets/floating_toast.dart';
import 'scan_models.dart';
import 'widgets/capture_view.dart';
import 'widgets/review_view.dart';

/// Scan sheet music with the camera: capture pages, then review them
/// (reorder, crop corners, rotate, contrast, black and white) and save a
/// PDF. Prototype: there is no camera, so "photos" are pages of the test
/// score, and nothing is saved.
class ScanScreen extends StatelessWidget {
  const ScanScreen({this.sourcePages, this.pageBuilder, super.key});

  /// Pages the stand-in source has when [pageBuilder] is given (default 4).
  final int? sourcePages;

  /// Draws a stand-in photo's page; tests pass one to skip the PDF.
  final ScanPageBuilder? pageBuilder;

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const ScanScreen()));

  @override
  Widget build(BuildContext context) {
    final builder = pageBuilder;
    return Scaffold(
      backgroundColor: EncoreColors.night,
      body: builder != null
          ? ScanFlow(sourcePages: sourcePages ?? 4, page: builder)
          : PdfDocumentViewBuilder.asset(
              testScoreAsset,
              builder: (context, document) => document == null
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: EncoreColors.amber,
                      ),
                    )
                  : ScanFlow(
                      sourcePages: document.pages.length,
                      page: (context, n) => PdfPageView(
                        document: document,
                        pageNumber: n,
                        decoration: const BoxDecoration(color: Colors.white),
                      ),
                    ),
            ),
    );
  }
}

/// Capture and review steps over one [ScanSession].
class ScanFlow extends StatefulWidget {
  const ScanFlow({required this.sourcePages, required this.page, super.key});

  final int sourcePages;
  final ScanPageBuilder page;

  @override
  State<ScanFlow> createState() => _ScanFlowState();
}

class _ScanFlowState extends State<ScanFlow> {
  late final _session = ScanSession(sourcePages: widget.sourcePages);
  late final _name = TextEditingController(text: _session.name);
  var _reviewing = false;

  @override
  void dispose() {
    _session.dispose();
    _name.dispose();
    super.dispose();
  }

  void _save() {
    showFloatingToast(context, _session.savedMessage);
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: _session,
        builder: (context, _) => _reviewing
            ? ReviewView(
                session: _session,
                page: widget.page,
                name: _name,
                onClose: () => Navigator.of(context).maybePop(),
                onAddPage: () => setState(() => _reviewing = false),
                onSave: _save,
              )
            : CaptureView(
                session: _session,
                page: widget.page,
                // With pages captured, closing the camera goes back to them.
                onClose: () => _session.count > 0
                    ? setState(() => _reviewing = true)
                    : Navigator.of(context).maybePop(),
                onDone: () => setState(() => _reviewing = true),
              ),
      ),
    );
  }
}
