import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show IconData;
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../../core/l10n/l10n.dart';
import '../annotation_session.dart';

/// The annotation rail's own settings, saved with the preferences: which
/// edge it sits on and which tools it carries (the rest are in More).
class RailPrefs extends ChangeNotifier {
  RailPrefs._();
  static final shared = RailPrefs._();

  static const defaultTools = [
    AnnotationTool.pencil,
    AnnotationTool.highlighter,
    AnnotationTool.eraser,
    AnnotationTool.stamps,
    AnnotationTool.text,
  ];

  /// On the right edge (else the left).
  bool right = true;

  /// The tools on the rail, in [AnnotationTool] order. Never empty.
  final List<AnnotationTool> tools = [...defaultTools];

  void setRight(bool r) {
    if (r == right) return;
    right = r;
    notifyListeners();
  }

  void swapSide() => setRight(!right);

  bool shows(AnnotationTool t) => tools.contains(t);

  /// Puts [t] on the rail or takes it off; the last tool stays.
  void toggle(AnnotationTool t) {
    if (tools.contains(t)) {
      if (tools.length == 1) return;
      tools.remove(t);
    } else {
      tools
        ..add(t)
        ..sort((a, b) => a.index - b.index);
    }
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
    'right': right,
    'tools': [for (final t in tools) t.name],
  };

  void fromJson(Map<String, Object?> j) {
    right = j['right'] as bool? ?? true;
    final names = AnnotationTool.values.asNameMap();
    final saved = [for (final n in (j['tools'] as List?) ?? const []) ?names[n]]
      ..sort((a, b) => a.index - b.index);
    tools
      ..clear()
      ..addAll(saved.isEmpty ? defaultTools : saved.toSet());
    notifyListeners();
  }
}

/// How each tool shows on the rail and in menus.
extension AnnotationToolLook on AnnotationTool {
  /// Null for Stamps, which shows a flat sign instead.
  IconData? get icon => switch (this) {
    AnnotationTool.pencil => TablerIcons.pencil,
    AnnotationTool.highlighter => TablerIcons.highlight,
    AnnotationTool.eraser => TablerIcons.eraser,
    AnnotationTool.stamps => null,
    AnnotationTool.shapes => TablerIcons.vector_spline,
    AnnotationTool.text => TablerIcons.cursor_text,
    AnnotationTool.select => TablerIcons.marquee_2,
  };

  String label(AppLocalizations l10n) => switch (this) {
    AnnotationTool.pencil => l10n.annotationToolPencil,
    AnnotationTool.highlighter => l10n.annotationToolHighlighter,
    AnnotationTool.eraser => l10n.annotationToolEraser,
    AnnotationTool.stamps => l10n.annotationToolStamps,
    AnnotationTool.shapes => l10n.annotationToolShapes,
    AnnotationTool.text => l10n.annotationToolText,
    AnnotationTool.select => l10n.annotationToolSelect,
  };
}
