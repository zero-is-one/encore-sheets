/// Ordered by distance, favouring the most recent direction of travel.
/// Failed entries never use a slot in the resident document budget.
List<int> documentWindow({
  required int current,
  required int length,
  required int direction,
  required bool Function(int) failed,
  bool idle = false,
  bool pressure = false,
}) {
  final ahead = pressure
      ? 2
      : idle
      ? 4
      : 3;
  final behind = pressure
      ? 2
      : idle
      ? 3
      : 2;
  final positions = <int>[];
  var forward = current;
  var backward = current;
  int next(int i, int step) {
    do {
      i += step;
    } while (i >= 0 && i < length && failed(i));
    return i;
  }

  for (var d = 0; d < ahead; d++) {
    forward = next(forward, direction);
    if (forward >= 0 && forward < length) positions.add(forward);
    if (d >= behind) continue;
    backward = next(backward, -direction);
    if (backward >= 0 && backward < length) positions.add(backward);
  }
  return positions;
}
