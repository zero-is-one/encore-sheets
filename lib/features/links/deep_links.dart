import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/widgets/app_toast.dart';
import '../reader/reader_screen.dart';
import 'encore_link.dart';

/// Opens `encore://` links, on a cold start and while running: a score
/// link reads that score; a setlist link plays that setlist. The reader is
/// the home screen, so the link's reader replaces everything open.
class DeepLinks {
  DeepLinks(this.navigator, {Stream<Uri>? links})
    : _links = links ?? _platformLinks();

  final GlobalKey<NavigatorState> navigator;
  final Stream<Uri> _links;
  StreamSubscription<Uri>? _sub;

  static Stream<Uri> _platformLinks() {
    try {
      return AppLinks().uriLinkStream;
    } on Object {
      return const Stream.empty();
    }
  }

  void start() {
    // A missing plugin (tests, unsupported platforms) just means no links.
    _sub ??= _links.listen(open, onError: (Object _) {});
  }

  void dispose() => unawaited(_sub?.cancel());

  /// Opens [uri] once the navigator is up (a cold start's link arrives
  /// before the first frame).
  void open(Uri uri) {
    final link = EncoreLink.parse(uri);
    if (link == null) return;
    final state = navigator.currentState;
    if (state == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => open(uri));
      return;
    }
    final target = resolveLink(link, Library.shared);
    if (target.score case final score?) {
      final setlistSlot = target.setlist?.resumeEntry?.slot;
      unawaited(
        state.pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) => ReaderScreen(
              score: score,
              setlist: target.setlist,
              setlistSlot: setlistSlot,
            ),
          ),
          (_) => false,
        ),
      );
    } else if (state.overlay case final overlay?) {
      // The navigator sits under the app's Localizations.
      showAppToastIn(overlay, target.missing!.message(state.context.l10n));
    }
  }
}
