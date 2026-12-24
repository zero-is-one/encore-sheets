import '../reader_gestures.dart';
import '../reader_models.dart';
import 'app_prefs.dart';
import 'general_settings.dart';
import 'stylus_actions.dart';

Map<String, Object?> readerToJson(ReaderPrefs p) => {
  'alwaysShowSeek': p.alwaysShowSeek,
  'seekMagnifier': p.seekMagnifier,
  'alwaysShowTabs': p.alwaysShowTabs,
  'autoHide': p.autoHide,
  'tapZones': p.tapZones,
  'swipe': p.swipe,
  for (final g in ReaderGesture.values) g.name: p.gestures[g]?.name ?? _nothing,
  for (final g in ReaderGesture.whileMarkingUp)
    _markupKey(g): p.markupGestures[g]?.name ?? _nothing,
  'left': p.left.name,
  'right': p.right.name,
  'leftEdge': p.leftEdge,
  'rightEdge': p.rightEdge,
  'corners': p.corners,
  'topLeft': p.topLeft.name,
  'topRight': p.topRight.name,
};

void readerFromJson(ReaderPrefs p, Map<String, Object?> j) {
  _gesturesFromJson(p, j);
  p
    ..alwaysShowSeek = j['alwaysShowSeek'] as bool? ?? p.alwaysShowSeek
    ..seekMagnifier = j['seekMagnifier'] as bool? ?? p.seekMagnifier
    ..alwaysShowTabs = j['alwaysShowTabs'] as bool? ?? p.alwaysShowTabs
    ..autoHide = j['autoHide'] as bool? ?? p.autoHide
    ..tapZones = j['tapZones'] as bool? ?? p.tapZones
    ..swipe = j['swipe'] as bool? ?? p.swipe
    ..left = ZoneAction.values.asNameMap()[j['left']] ?? p.left
    ..right = ZoneAction.values.asNameMap()[j['right']] ?? p.right
    ..leftEdge = (j['leftEdge'] as num?)?.toDouble() ?? p.leftEdge
    ..rightEdge = (j['rightEdge'] as num?)?.toDouble() ?? p.rightEdge
    ..corners = j['corners'] as bool? ?? p.corners
    ..topLeft = CornerAction.values.asNameMap()[j['topLeft']] ?? p.topLeft
    ..topRight = CornerAction.values.asNameMap()[j['topRight']] ?? p.topRight;
}

/// Saved for a gesture that does nothing.
const _nothing = 'nothing';

/// Where [g]'s action while marking up is saved.
String _markupKey(ReaderGesture g) => 'markup.${g.name}';

/// Reads each gesture's action by name; one not in [j] (or set to an
/// action this version lacks) stays as it is.
void _gesturesFromJson(ReaderPrefs p, Map<String, Object?> j) {
  final gestures = p.gestures;
  // Holding used to be a switch, for the display options and before that
  // for markup: whoever turned it off keeps it off.
  final held = j['holdForDisplay'] ?? j['holdToAnnotate'];
  if (held == true) gestures[ReaderGesture.hold] = ReaderAction.display;
  if (held == false) gestures.remove(ReaderGesture.hold);
  void read<T extends Enum>(
    Map<ReaderGesture, T> into,
    ReaderGesture g,
    Object? name,
    List<T> actions,
  ) {
    if (name == _nothing) {
      into.remove(g);
    } else if (actions.asNameMap()[name] case final a?) {
      into[g] = a;
    }
  }

  for (final g in ReaderGesture.values) {
    read(gestures, g, j[g.name], ReaderAction.values);
  }
  for (final g in ReaderGesture.whileMarkingUp) {
    read(p.markupGestures, g, j[_markupKey(g)], MarkupAction.values);
  }
}

Map<String, Object?> stylusToJson(StylusPrefs s) => {
  'tilt': s.tilt,
  'startOnTouch': s.startOnTouch,
  'returnOnLift': s.returnOnLift,
  'returnDelay': s.returnDelay,
  'button': s.button?.saved ?? StylusAction.nothing,
  for (final g in PencilGesture.values)
    g.name: s.pencil[g]?.saved ?? StylusAction.nothing,
  'fingerDraws': s.fingerDraws,
  'leftHanded': s.leftHanded,
};

void stylusFromJson(StylusPrefs s, Map<String, Object?> j) {
  // The side button's Highlighter became First flat pen: it drew with
  // the first flat-ended saved pen.
  final button = j['button'];
  s
    ..tilt = j['tilt'] as bool? ?? s.tilt
    ..startOnTouch = j['startOnTouch'] as bool? ?? s.startOnTouch
    ..returnOnLift = j['returnOnLift'] as bool? ?? s.returnOnLift
    ..returnDelay = j['returnDelay'] as int? ?? s.returnDelay
    ..button = button == 'Highlighter'
        ? StylusAction.firstFlatPen
        : StylusAction.read(button, StylusAction.forButton, s.button)
    ..fingerDraws = j['fingerDraws'] as bool? ?? s.fingerDraws
    ..leftHanded = j['leftHanded'] as bool? ?? s.leftHanded;
  for (final g in PencilGesture.values) {
    final a = StylusAction.read(j[g.name], StylusAction.forPencil, s.pencil[g]);
    a == null ? s.pencil.remove(g) : s.pencil[g] = a;
  }
}

Map<String, Object?> displayToJson(DisplayOptions d) => {
  'twoUp': d.twoUp,
  'paper': d.paper.name,
  'fit': d.fit.name,
  'continuous': d.continuous,
  'advance': d.advance.name,
  'scrollStep': d.scrollStep.name,
  'turnBy': d.turnBy.name,
  'reflow': d.reflow,
  'reflowZoom': d.reflowZoom,
  'reflowFrom': d.reflowFrom.name,
  'pageSeconds': d.pageSeconds,
  'scrollSeconds': d.scrollSeconds,
  'reflowSeconds': d.reflowSeconds,
  'scrollMove': d.scrollMove.name,
  'scrollNext': d.scrollNext,
};

/// Reflow's speed in older versions was a step from 0 to 8: its seconds a
/// screen.
const _oldReflowSpeeds = [60, 45, 34, 26, 20, 15, 11, 8, 6];

/// The saved display options. The Half page view of older versions is
/// Pages with half-page turns.
DisplayOptions displayFromJson(Map<String, Object?> j) => DisplayOptions()
  ..twoUp = j['twoUp'] as bool? ?? false
  ..paper = Paper.values.asNameMap()[j['paper']] ?? Paper.white
  // Auto (saved as 'best') was Fit width sideways and looked the same
  // upright, so it reads as Fit width.
  ..fit = FitMode.values.asNameMap()[j['fit']] ?? FitMode.width
  ..continuous = j['continuous'] as bool? ?? false
  ..advance =
      PageAdvance.values.asNameMap()[j['advance']] ?? PageAdvance.visible
  ..scrollStep =
      ScrollStep.values.asNameMap()[j['scrollStep']] ?? ScrollStep.most
  // Half page turns of older versions stopped at the split lines.
  ..turnBy =
      TurnBy.values.asNameMap()[j['turnBy']] ??
      ((j['halfTurns'] as bool? ?? false) || (j['halfPage'] as bool? ?? false)
          ? TurnBy.splits
          : TurnBy.page)
  ..reflow = j['reflow'] as bool? ?? false
  ..reflowZoom = ((j['reflowZoom'] as num?)?.toDouble() ?? 1.5).clamp(1, 3)
  ..reflowFrom = ViewMode.values.asNameMap()[j['reflowFrom']] ?? ViewMode.pages
  ..pageSeconds = j['pageSeconds'] as int? ?? 12
  ..scrollSeconds = j['scrollSeconds'] as int? ?? 18
  ..reflowSeconds =
      j['reflowSeconds'] as int? ??
      _oldReflowSpeeds.elementAtOrNull(j['reflowSpeed'] as int? ?? 4) ??
      20
  ..scrollMove =
      ScrollMove.values.asNameMap()[j['scrollMove']] ?? ScrollMove.smooth
  ..scrollNext = j['scrollNext'] as bool? ?? true;
