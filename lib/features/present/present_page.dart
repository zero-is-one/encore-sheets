import 'package:material_ui/material_ui.dart';

import '../reader/reader_models.dart';

/// What the second screen shows: a page (or, in two-up, a spread) of a
/// score's PDF, from its file ([path]) or a bundled [asset], on [paper].
/// Always the music only: no markings or controls.
@immutable
class PresentPage {
  const PresentPage({
    required this.page,
    this.path,
    this.asset,
    this.twoUp = false,
    this.paper = Paper.white,
  });

  /// 0-based page index (the left page in two-up).
  final int page;
  final String? path;
  final String? asset;
  final bool twoUp;
  final Paper paper;

  /// The document's identity: a new one means opening another file.
  String get source => path ?? 'asset:$asset';

  Map<String, Object?> toMap() => {
    'path': path,
    'asset': asset,
    'page': page,
    'twoUp': twoUp,
    'paper': paper.name,
  };

  /// From [toMap] as the platform channel delivers it (null when it isn't
  /// one).
  static PresentPage? fromMap(Object? m) {
    if (m is! Map) return null;
    final page = m['page'];
    if (page is! int) return null;
    return PresentPage(
      page: page,
      path: m['path'] as String?,
      asset: m['asset'] as String?,
      twoUp: m['twoUp'] == true,
      paper: Paper.values.asNameMap()[m['paper']] ?? Paper.white,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PresentPage &&
      other.page == page &&
      other.path == path &&
      other.asset == asset &&
      other.twoUp == twoUp &&
      other.paper == paper;

  @override
  int get hashCode => Object.hash(page, path, asset, twoUp, paper);
}
