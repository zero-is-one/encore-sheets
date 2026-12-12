import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import 'page_shape.dart';

/// Opens [documentRef] and builds with its document (null while it
/// loads), like pdfrx's `PdfDocumentViewBuilder`, but without building
/// again for every batch of pages pdfrx measures: only when the number of
/// pages changes or the last of them is measured, and at most once a frame.
/// A reader builds everything on its page from here, so a build per batch
/// would build the whole reader again and again as a score opens. The
/// pages are measured as background work ([measurePages]), after the
/// pages on screen are drawn.
class DocumentBuilder extends StatefulWidget {
  const DocumentBuilder({
    required this.documentRef,
    required this.builder,
    super.key,
  });

  final PdfDocumentRef documentRef;
  final PdfDocumentViewBuilderFunction builder;

  @override
  State<DocumentBuilder> createState() => _DocumentBuilderState();
}

class _DocumentBuilderState extends State<DocumentBuilder> {
  late PdfDocumentListenable _listenable;
  StreamSubscription<PdfDocumentEvent>? _events;
  PdfDocument? _document;
  int _pageCount = 0;
  bool _measured = false;
  bool _buildScheduled = false;

  @override
  void initState() {
    super.initState();
    unawaited(pdfrxFlutterInitialize());
    _listen();
  }

  @override
  void didUpdateWidget(DocumentBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.documentRef.key == oldWidget.documentRef.key) return;
    _listenable.removeListener(_changed);
    _listen();
  }

  @override
  void dispose() {
    _events?.cancel();
    _listenable.removeListener(_changed);
    super.dispose();
  }

  void _listen() {
    _listenable = widget.documentRef.resolveListenable()..addListener(_changed);
    unawaited(_listenable.load());
    _follow(_listenable.document);
  }

  /// The document opened, failed, or was replaced.
  void _changed() {
    if (!mounted) return;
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

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _listenable.document);
}
