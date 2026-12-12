import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('large launch transfers indexes and incremental save state', () async {
    final tmp = await Directory.systemTemp.createTemp('encore-launch-');
    try {
      await AppStorage.init(dir: tmp);
      await Library.load();
      final lib = Library.shared;
      lib.batch(() {
        for (var i = 1; i <= 1001; i++) {
          lib.add(
            Score(id: lib.nextScoreId, title: 'Study $i', tags: ['Piano']),
          );
        }
      });
      await Library.load();
      final saved = Library.shared;
      expect(saved.resumeScore?.id, 1001);
      expect(saved.scoreByUid(saved.byId(55).uid)?.title, 'Study 55');
      saved.opened(55);
      saved.update(saved.byId(55).copyWith(tags: ['Strings']));
      await Library.load();
      expect(Library.shared.resumeScore?.tags, ['Strings']);
      expect(Library.shared.scores.length, 1001);
    } finally {
      await Library.close();
      AppStorage.reset();
      await tmp.delete(recursive: true);
    }
  });
}
