import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/unsaved_work.dart';
import 'reader_models.dart';
import 'reader_screen.dart';
import 'search/recent_searches.dart';
import 'settings/general_settings.dart';
import 'tabs/reader_tabs.dart';

/// Replaces the open reader with [score], read from [setlist] if given.
/// [continuing] marks a move to another piece of the same setlist (a page
/// turn past the end, or picking it from the setlist's running order): the
/// new reader keeps the controls hidden and briefly names the piece, so
/// nothing pops up over the music mid-performance. A piece already shown
/// beside this one ([swiped]) swaps in with no route animation, so a
/// setlist reads as one score; [page] (-1: the last page), [direction]
/// and [swiped] carry the turn into the new reader (see [ReaderScreen]);
/// [controls] keeps the controls showing.
/// [perform] opens it in performance mode, and [details] with its details
/// showing. [instant] swaps it in with no animation (switching tabs), and
/// [pop] opens with that toolbar popover open.
/// A turn into a piece that isn't already beside this one slides
/// the new reader in from that side.
/// What's being typed over the reader (a loop's name) is saved first.
void replaceReader(
  BuildContext context,
  Score score, {
  Setlist? setlist,
  int? setlistSlot,
  bool continuing = false,
  bool perform = false,
  int? page,
  int direction = 0,
  bool swiped = false,
  bool controls = false,
  bool details = false,
  bool instant = false,
  ReaderPop? pop,
}) {
  // Not in a screen over the reader.
  if (ModalRoute.isCurrentOf(context) ?? true) UnsavedWork.finishTyping();
  final g = GeneralSettings.shared;
  final slide =
      continuing &&
      direction != 0 &&
      !swiped &&
      !g.reduceMotion &&
      !Motion.reduced &&
      g.transition != PageTransition.off;
  Widget reader(BuildContext _) => ReaderScreen(
    score: score,
    setlist: setlist,
    setlistSlot: setlistSlot,
    continuing: continuing,
    perform: perform,
    page: page,
    direction: direction,
    // Sliding in: the page arrives with the route, so no turn animation.
    swiped: swiped || slide,
    controls: controls,
    details: details,
    pop: pop,
  );
  Navigator.of(context).pushReplacement(
    continuing || instant
        ? PageRouteBuilder<void>(
            pageBuilder: (context, _, _) => reader(context),
            transitionDuration: slide
                ? const Duration(milliseconds: 300)
                : Duration.zero,
            reverseTransitionDuration: Duration.zero,
            transitionsBuilder: (_, animation, _, child) => slide
                ? SlideTransition(
                    position:
                        Tween(
                          begin: Offset(direction.sign.toDouble(), 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  )
                : child,
          )
        : MaterialPageRoute<void>(builder: reader),
  );
}

/// 0-based position of [score] in [setlist] (-1 if it isn't in it).
int setlistIndex(Setlist setlist, Score score) =>
    setlist.scoreIds.indexOf(score.id);

/// Reads from [setlist], starting at its current score (the first one,
/// unless it is the setlist being played). Already reading it ([current]):
/// stays on the current score and runs [onSame]. Does nothing for an empty
/// setlist.
void openSetlist(
  BuildContext context,
  Setlist setlist, {
  required Setlist? current,
  required VoidCallback onSame,
}) {
  final entry = setlist.resumeEntry;
  if (entry == null) return;
  RecentSearches.shared.openedSetlist(setlist.id);
  if (current?.id == setlist.id) {
    ReaderTabs.shared.fill();
    onSame();
    return;
  }
  replaceReader(
    context,
    entry.score,
    setlist: setlist,
    setlistSlot: entry.slot,
  );
}
