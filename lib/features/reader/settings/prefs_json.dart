import '../reader_models.dart';
import 'app_prefs.dart';

Map<String, Object?> readerToJson(ReaderPrefs p) => {
  'alwaysShowSeek': p.alwaysShowSeek,
  'autoHide': p.autoHide,
  'pagePill': p.pagePill,
  'tapZones': p.tapZones,
  'swipe': p.swipe,
  'holdToAnnotate': p.holdToAnnotate,
  'left': p.left.name,
  'right': p.right.name,
  'leftEdge': p.leftEdge,
  'rightEdge': p.rightEdge,
  'corners': p.corners,
  'topLeft': p.topLeft.name,
  'topRight': p.topRight.name,
};

void readerFromJson(ReaderPrefs p, Map<String, Object?> j) {
  p
    ..alwaysShowSeek = j['alwaysShowSeek'] as bool? ?? p.alwaysShowSeek
    ..autoHide = j['autoHide'] as bool? ?? p.autoHide
    ..pagePill = j['pagePill'] as bool? ?? p.pagePill
    ..tapZones = j['tapZones'] as bool? ?? p.tapZones
    ..swipe = j['swipe'] as bool? ?? p.swipe
    ..holdToAnnotate = j['holdToAnnotate'] as bool? ?? p.holdToAnnotate
    ..left = ZoneAction.values.asNameMap()[j['left']] ?? p.left
    ..right = ZoneAction.values.asNameMap()[j['right']] ?? p.right
    ..leftEdge = (j['leftEdge'] as num?)?.toDouble() ?? p.leftEdge
    ..rightEdge = (j['rightEdge'] as num?)?.toDouble() ?? p.rightEdge
    ..corners = j['corners'] as bool? ?? p.corners
    ..topLeft = CornerAction.values.asNameMap()[j['topLeft']] ?? p.topLeft
    ..topRight = CornerAction.values.asNameMap()[j['topRight']] ?? p.topRight;
}

Map<String, Object?> stylusToJson(StylusPrefs s) => {
  'pressure': s.pressure,
  'tilt': s.tilt,
  'startOnTouch': s.startOnTouch,
  'returnOnLift': s.returnOnLift,
  'returnDelay': s.returnDelay,
  'button': s.button,
  'fingerDraws': s.fingerDraws,
};

void stylusFromJson(StylusPrefs s, Map<String, Object?> j) {
  s
    ..pressure = j['pressure'] as bool? ?? s.pressure
    ..tilt = j['tilt'] as bool? ?? s.tilt
    ..startOnTouch = j['startOnTouch'] as bool? ?? s.startOnTouch
    ..returnOnLift = j['returnOnLift'] as bool? ?? s.returnOnLift
    ..returnDelay = j['returnDelay'] as int? ?? s.returnDelay
    ..button = j['button'] as String? ?? s.button
    ..fingerDraws = j['fingerDraws'] as bool? ?? s.fingerDraws;
}

Map<String, Object?> displayToJson(DisplayOptions d) => {
  'twoUp': d.twoUp,
  'halfPage': d.halfPage,
  'paper': d.paper.name,
  'fit': d.fit.name,
  'continuous': d.continuous,
  'remember': d.remember,
  'reflow': d.reflow,
  'pageSeconds': d.pageSeconds,
  'scrollSeconds': d.scrollSeconds,
  'scrollNext': d.scrollNext,
};

DisplayOptions displayFromJson(Map<String, Object?> j) => DisplayOptions()
  ..twoUp = j['twoUp'] as bool? ?? false
  ..halfPage = j['halfPage'] as bool? ?? false
  ..paper = Paper.values.asNameMap()[j['paper']] ?? Paper.white
  ..fit = FitMode.values.asNameMap()[j['fit']] ?? FitMode.best
  ..continuous = j['continuous'] as bool? ?? false
  ..remember = j['remember'] as bool? ?? true
  ..reflow = j['reflow'] as bool? ?? false
  ..pageSeconds = j['pageSeconds'] as int? ?? 12
  ..scrollSeconds = j['scrollSeconds'] as int? ?? 18
  ..scrollNext = j['scrollNext'] as bool? ?? true;
