import 'dart:convert';
import 'dart:io';

import 'build_info.dart';
import 'error_log.dart';

/// A problem as the user reports it: a GitHub issue or an email, filled in
/// with which build and system it was and, for an error, what the app was
/// doing and where it stopped. Issues are public, so nothing of the user's
/// goes in: no file names, titles, folders or device name. Kept in English:
/// the developers read it.
class ProblemReport {
  /// A problem the user noticed, with no error to show for it.
  ProblemReport.noticed()
    : where = '',
      what = '',
      frames = const [],
      build = BuildInfo.full;

  /// [error], caught while doing [where] (a few words, in English).
  ProblemReport.of(this.where, Object error, [StackTrace? stack])
    : what = ErrorLog.describe(error),
      frames = _clean(stack ?? (error is Error ? error.stackTrace : null)),
      build = BuildInfo.full;

  ProblemReport._(this.where, this.what, this.frames, this.build);

  static const email = 'issues@encoresheets.com';
  static final _newIssue = Uri.parse(
    'https://github.com/zero-is-one/encore-sheets/issues/new',
  );

  /// Windows opens no address longer than about 2,080 characters.
  static const maxAddress = 2000;
  static const _maxFrames = 20;

  final String where;

  /// The error, without anything of the user's ([ErrorLog.describe]).
  final String what;

  /// The stack trace, one line per frame.
  final List<String> frames;

  /// The build it happened in.
  final String build;

  bool get hasError => what.isNotEmpty;

  /// The same for everyone who meets this bug, in every version that still
  /// has it: from the error's type and the functions it came through, not
  /// its line numbers. Empty without an error.
  late final String code = _code();

  String _code() {
    if (!hasError) return '';
    final ours = [
      for (final f in frames)
        if (_ourFrame.firstMatch(f) case final m?) '${m[1]} ${m[2]}',
    ].take(3);
    var hash = 0x811c9dc5;
    for (final b in utf8.encode([where, _type, ...ours].join('\n'))) {
      hash = ((hash ^ b) * 0x01000193) & 0xffffffff;
    }
    final short = (hash >> 16) ^ (hash & 0xffff);
    return 'E-${short.toRadixString(16).toUpperCase().padLeft(4, '0')}';
  }

  static final _ourFrame = RegExp(
    r'^#\d+\s+(.+) \(package:encore_sheets/([^:)]+)',
  );

  String get _type => what.split(':').first;

  String get title => hasError ? '[$code] $where: $_type' : '';

  /// What's sent: all of it, or only the first [frameCount] frames.
  String details([int frameCount = _maxFrames]) => [
    'Encore Sheets $build',
    'System: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    if (hasError) ...[
      'Problem: $code, $where',
      what,
      ...frames.take(frameCount),
    ],
  ].join('\n');

  /// The bug report form on GitHub (`.github/ISSUE_TEMPLATE/bug_report.yml`)
  /// with the details in it.
  Uri get issueUri => _fitting(
    (details) => _newIssue.replace(
      queryParameters: {
        'template': 'bug_report.yml',
        if (hasError) 'title': title,
        'details': details,
      },
    ),
  );

  /// An email under [prompt], which asks what happened.
  Uri emailUri(String prompt) => _fitting((details) {
    final subject = hasError
        ? 'Encore Sheets problem $title'
        : 'Encore Sheets problem';
    final body = '$prompt\n\n\n\n---\n$details'.replaceAll('\n', '\r\n');
    // Mail apps show the + that queryParameters writes for a space.
    return Uri.parse(
      'mailto:$email?subject=${Uri.encodeComponent(subject)}'
      '&body=${Uri.encodeComponent(body)}',
    );
  });

  /// [address] with as many frames as fit in [maxAddress].
  Uri _fitting(Uri Function(String details) address) {
    for (var n = frames.length.clamp(0, _maxFrames); n > 0; n--) {
      final uri = address(details(n));
      if ('$uri'.length <= maxAddress) return uri;
    }
    return address(details(0));
  }

  Map<String, Object?> toJson() => {
    'where': where,
    'what': what,
    'frames': frames,
    'build': build,
  };

  /// Throws when [json] isn't a report.
  static ProblemReport fromJson(Map<String, Object?> json) => ProblemReport._(
    json['where']! as String,
    json['what']! as String,
    (json['frames']! as List).cast<String>(),
    json['build']! as String,
  );

  /// Builds made on a developer's computer name its folders.
  static final _folders = RegExp(r'file://[^\s)]*/');

  static List<String> _clean(StackTrace? stack) => [
    if (stack != null)
      for (final line in '$stack'.trim().split('\n').take(_maxFrames))
        if (line.trim().isNotEmpty)
          line.trim().replaceAll(_folders, '').replaceAll(RegExp(' +'), ' '),
  ];
}
