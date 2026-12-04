import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'page_shape.dart';

/// Runs [builder] at once, and again when [document]'s pages are all
/// measured ([measurePages]), so page shapes read from it are real.
class MeasuredPages extends StatefulWidget {
  const MeasuredPages({
    required this.document,
    required this.builder,
    super.key,
  });

  final PdfDocument document;
  final WidgetBuilder builder;

  @override
  State<MeasuredPages> createState() => _MeasuredPagesState();
}

class _MeasuredPagesState extends State<MeasuredPages> {
  @override
  void initState() {
    super.initState();
    _measure();
  }

  @override
  void didUpdateWidget(MeasuredPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.document, widget.document)) _measure();
  }

  void _measure() {
    final document = widget.document;
    if (pagesMeasured(document)) return;
    unawaited(
      measurePages(document).then((_) {
        if (mounted && identical(widget.document, document)) setState(() {});
      }),
    );
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
