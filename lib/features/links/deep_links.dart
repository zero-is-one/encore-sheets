import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:material_ui/material_ui.dart';

import '../../app.dart' show homeScreen;
import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/unsaved_work.dart';
import '../../core/widgets/app_toast.dart';
import '../reader/reader_models.dart';
import '../reader/reader_screen.dart';
import '../reader/search/recent_searches.dart';
import 'encore_link.dart';

/// Opens `encore://` links, on a cold start and while running: a score
/// link reads that score; a setlist link plays that setlist, at the piece it
/// names; `encore://setlists` shows the Setlists list. The reader is the
/// home screen, so the link's reader replaces everything open, unless it's
/// already on that piece.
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
  /// before the first frame), and what it takes away is saved: not at all
  /// if that couldn't be.
  void open(Uri uri) {
    final link = EncoreLink.parse(uri);
    if (link == null) return;
    final state = navigator.currentState;
    if (state == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => open(uri));
      return;
    }
    if (UnsavedWork.save() case final saving?) {
      unawaited(
        saving.then((saved) {
          if (saved && state.mounted) _go(state, link);
        }),
      );
      return;
    }
    _go(state, link);
  }

  void _go(NavigatorState state, EncoreLink link) {
    final library = Library.shared;
    if (link is SetlistsLink) {
      // An empty library's home screen is the welcome: nothing to list.
      if (library.scores.isEmpty) {
        state.popUntil((route) => route.isFirst);
        return;
      }
      unawaited(
        state.pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) => homeScreen(pop: ReaderPop.setlists),
          ),
          (_) => false,
        ),
      );
      return;
    }
    final target = resolveLink(link, library);
    if (target.score case final score?) {
      if (target.setlist case final setlist?) {
        RecentSearches.shared.openedSetlist(setlist.id);
      }
      // Already reading that piece of the setlist: leave the reader as it
      // is, with its page, markup and metronome.
      if (target.setlist case final setlist?
          when library.openId == score.id &&
              library.activeSetlistId == setlist.id &&
              library.activePosition == target.slot! + 1) {
        state.popUntil((route) => route.isFirst);
        return;
      }
      unawaited(
        state.pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) => ReaderScreen(
              score: score,
              setlist: target.setlist,
              setlistSlot: target.slot,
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
