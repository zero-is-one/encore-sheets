import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(UnsavedWork.savers.clear);

  test('waits only for what has to be waited for', () async {
    var saved = 0;
    UnsavedWork.savers.add(() {
      saved++;
      return null;
    });
    expect(UnsavedWork.save(), isNull);
    expect(saved, 1);

    UnsavedWork.savers.add(() async => true);
    expect(await UnsavedWork.save(), isTrue);
    UnsavedWork.savers.add(() async => false);
    expect(await UnsavedWork.save(), isFalse);
    expect(saved, 3);
  });
}
