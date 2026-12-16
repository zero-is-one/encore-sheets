import 'dart:convert';
import 'dart:typed_data';

import 'ensemble_protocol.dart';

/// The page a spread follower shows: drawn by the leader with its ink.
class MirrorFrame {
  const MirrorFrame({
    required this.page,
    required this.png,
    required this.aspect,
    this.marks = const [],
  });

  factory MirrorFrame.fromJson(Map<Object?, Object?> m) => MirrorFrame(
    page: (m['page'] as num?)?.toInt() ?? 0,
    png: base64Decode(m['png'] as String? ?? ''),
    aspect: (m['aspect'] as num?)?.toDouble() ?? 0.77,
    marks: [
      for (final x in (m['marks'] as List?) ?? const [])
        if (x is Map) MirrorMark.fromJson(x),
    ],
  );

  /// 0-based page of the leader's score.
  final int page;
  final Uint8List png;

  /// Width over height.
  final double aspect;
  final List<MirrorMark> marks;

  Map<String, Object?> toJson() => {
    't': EnsembleMsg.mirror,
    'page': page,
    'png': base64Encode(png),
    'aspect': aspect,
    'marks': [for (final m in marks) m.toJson()],
  };
}
