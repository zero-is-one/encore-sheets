import '../../../core/l10n/l10n.dart';
import '../templates.dart';

/// Blank paper a score can start from.
sealed class Paper {
  const Paper();

  /// Names it in saved data.
  String get key;

  String label(AppLocalizations l10n);
}

/// One of the app's own papers.
class BuiltInPaper extends Paper {
  const BuiltInPaper(this.template);

  final ScoreTemplate template;

  @override
  String get key => template.name;

  @override
  String label(AppLocalizations l10n) => template.label(l10n);
}

/// A PDF the user added as paper (`papers/<uid>.pdf` in the library
/// folder).
class OwnPaper extends Paper {
  const OwnPaper({
    required this.uid,
    required this.name,
    required this.addedAt,
    required this.updatedAt,
    this.pages = 1,
  });

  static OwnPaper? fromJson(Object? json) {
    if (json is! Map) return null;
    final uid = json['uid'];
    if (uid is! String || uid.isEmpty) return null;
    DateTime? at(String key) =>
        DateTime.tryParse(json[key] as String? ?? '')?.toUtc();
    final added = at('added') ?? DateTime.utc(1970);
    return OwnPaper(
      uid: uid,
      name: json['name'] as String? ?? '',
      addedAt: added,
      updatedAt: at('updated') ?? added,
      pages: json['pages'] as int? ?? 1,
    );
  }

  final String uid;
  final String name;

  /// In UTC, as is [updatedAt]: when it was last renamed or replaced.
  final DateTime addedAt;
  final DateTime updatedAt;

  /// Pages in its PDF, which a longer score repeats in order.
  final int pages;

  /// Its PDF, relative to the library folder.
  String get file => fileOf(uid);

  static String fileOf(String uid) => 'papers/$uid.pdf';

  @override
  String get key => uid;

  @override
  String label(AppLocalizations l10n) => name;

  OwnPaper copyWith({String? name, DateTime? updatedAt}) => OwnPaper(
    uid: uid,
    name: name ?? this.name,
    addedAt: addedAt,
    updatedAt: updatedAt ?? this.updatedAt,
    pages: pages,
  );

  Map<String, Object?> toJson() => {
    'uid': uid,
    'name': name,
    'added': addedAt.toIso8601String(),
    'updated': updatedAt.toIso8601String(),
    'pages': pages,
  };
}
