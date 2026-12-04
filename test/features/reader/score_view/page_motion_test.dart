import 'package:encore_sheets/features/reader/score_view/page_motion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sliding lasts while any view slides', () {
    final a = Object();
    final b = Object();
    expect(pageSliding.value, isFalse);
    setPageSliding(a, true);
    setPageSliding(b, true);
    expect(pageSliding.value, isTrue);
    // One reader closing mid-slide doesn't end the other's.
    setPageSliding(a, false);
    expect(pageSliding.value, isTrue);
    setPageSliding(b, false);
    expect(pageSliding.value, isFalse);
  });

  test('a view stopping twice, or one never sliding, changes nothing', () {
    final a = Object();
    setPageSliding(a, false);
    expect(pageSliding.value, isFalse);
    setPageSliding(a, true);
    setPageSliding(a, true);
    setPageSliding(a, false);
    expect(pageSliding.value, isFalse);
  });
}
