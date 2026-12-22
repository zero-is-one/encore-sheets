import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import 'open_documents.dart';
import 'page_shape.dart';

/// Opens [documentRef] and builds with its document (null while it
/// loads), like pdfrx's `PdfDocumentViewBuilder`, but without building
/// again for every batch of pages pdfrx measures: only when the number of
/// pages changes or the last of them is measured, and at most once a frame.
/// A reader builds everything on its page from here, so a build per batch
/// would build the whole reader again and again as a score opens. The
/// pages are measured as background work ([measurePages]), after the
/// pages on screen are drawn.
///
/// A document that fails to open builds [errorBuilder] instead, when given
/// (without one, [builder] keeps getting null).
class DocumentBuilder extends StatefulWidget {
  const DocumentBuilder({
    required this.documentRef,
    required this.builder,
    this.errorBuilder,
    super.key,
  });

  final PdfDocumentRef documentRef;
  final PdfDocumentViewBuilderFunction builder;
  final DocumentErrorBuilder? errorBuilder;

  @override
  State<DocumentBuilder> createState() => _DocumentBuilderState();
}

class _DocumentBuilderState extends State<DocumentBuilder>
    implements OpenDocumentHolder {
  late PdfDocumentListenable _listenable;
  StreamSubscription<PdfDocumentEvent>? _events;
  PdfDocument? _document;
  int _pageCount = 0;
  bool _measured = false;
  bool _buildScheduled = false;

  /// Opening the document again after it failed: [DocumentBuilder.builder]
  /// shows meanwhile (with null), not the error.
  bool _retrying = false;

  /// Its file is closed for a moment ([OpenDocuments]): [_document] from
  /// before is still built with, so what's on screen stays, until it's
  /// open again ([_reopening]: on its way).
  bool _closed = false;
  bool _reopening = false;

  @override
  void initState() {
    super.initState();
    OpenDocuments.add(this);
    unawaited(pdfrxFlutterInitialize());
    _listen();
  }

  @override
  void didUpdateWidget(DocumentBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.documentRef.key == oldWidget.documentRef.key) return;
    if (_closed) {
      if (_reopening) {
        _listenable.removeListener(_changed);
        reopenDocuments();
      }
      return;
    }
    _listenable.removeListener(_changed);
    _listen();
  }

  @override
  void dispose() {
    OpenDocuments.remove(this);
    _events?.cancel();
    _listenable.removeListener(_changed);
    super.dispose();
  }

  @override
  void closeDocuments() {
    _closed = true;
    _reopening = false;
    _events?.cancel();
    _events = null;
    _listenable.removeListener(_changed);
  }

  @override
  void reopenDocuments() {
    if (!_closed) return;
    _reopening = true;
    _listenable = widget.documentRef.resolveListenable()..addListener(_changed);
    unawaited(_listenable.load());
    // Open already, for another widget.
    if (_listenable.loadAttempted) _changed();
  }

  void _listen() {
    _listenable = widget.documentRef.resolveListenable()..addListener(_changed);
    unawaited(_listenable.load());
    _follow(_listenable.document);
  }

  /// The document opened, failed, or was replaced.
  void _changed() {
    if (!mounted) return;
    if (_closed) {
      if (!_listenable.loadAttempted) return;
      _closed = _reopening = false;
    }
    _follow(_listenable.document);
    setState(() {});
  }

  void _follow(PdfDocument? document) {
    if (identical(document, _document)) return;
    _events?.cancel();
    _events = null;
    _document = document;
    if (document == null) return;
    _pageCount = document.pages.length;
    _measured = pagesMeasured(document);
    _events = document.events.listen((event) {
      if (event.type != PdfDocumentEventType.pageStatusChanged ||
          !identical(_document, document)) {
        return;
      }
      final count = document.pages.length;
      final measured = pagesMeasured(document);
      if (count == _pageCount && measured == _measured) return;
      _pageCount = count;
      _measured = measured;
      _scheduleBuild();
    });
    unawaited(measurePages(document));
  }

  void _scheduleBuild() {
    if (_buildScheduled) return;
    _buildScheduled = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _buildScheduled = false;
      if (mounted) setState(() {});
    });
  }

  /// Opens the document again after it failed.
  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    try {
      await _listenable.load(forceReload: true);
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_closed) return widget.builder(context, _document);
    final document = _listenable.document;
    final error = _listenable.error;
    final onError = widget.errorBuilder;
    if (document == null && error != null && onError != null && !_retrying) {
      return onError(context, error, () => unawaited(_retry()));
    }
    return widget.builder(context, document);
  }
}

/// Builds in place of a document that failed to open with [error];
/// [retry] tries to open it again.
typedef DocumentErrorBuilder = Widget Function(
  BuildContext context,
  Object error,
  VoidCallback retry,
);
