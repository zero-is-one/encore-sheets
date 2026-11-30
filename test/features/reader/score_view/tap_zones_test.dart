import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/tap_zones.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('edges and centre follow the zone settings', () {
    final p = ReaderPrefs()
      ..leftEdge = 0.3
      ..right = ZoneAction.markup;
    expect(hitZone(p, const Offset(0.2, 0.5)).action, ZoneAction.previous);
    expect(hitZone(p, const Offset(0.35, 0.5)).action, ZoneAction.controls);
    expect(hitZone(p, const Offset(0.9, 0.5)).action, ZoneAction.markup);
  });

  test('the centre always toggles the controls', () {
    final p = ReaderPrefs()
      ..left = ZoneAction.nothing
      ..right = ZoneAction.nothing;
    expect(hitZone(p, const Offset(0.5, 0.5)).action, ZoneAction.controls);
  });

  test('with tap zones off the edges act like the centre', () {
    final p = ReaderPrefs()..tapZones = false;
    final hit = hitZone(p, const Offset(0.05, 0.5));
    expect(hit.edge, 0);
    expect(hit.action, ZoneAction.controls);
  });

  test('corners count only when on and active', () {
    final p = ReaderPrefs()..corners = true;
    const corner = Offset(0.05, 0.05);
    expect(hitZone(p, corner).corner, isNull);
    expect(hitZone(p, corner, cornersActive: true).corner, CornerAction.scores);
    expect(
      hitZone(p, const Offset(0.95, 0.05), cornersActive: true).corner,
      CornerAction.lastTool,
    );
  });
}
