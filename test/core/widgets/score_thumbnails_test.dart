import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/widgets/score_thumbnails.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('thumbnail disk reads populate memory and invalidate by path', () async {
    final tmp = await Directory.systemTemp.createTemp('encore-covers-');
    try {
      await AppStorage.init(dir: tmp);
      ScoreThumbnails.enabled = true;
      const score = Score(id: 321, title: 'Cover', file: 'cover.pdf');
      final file = AppStorage.file('cover.pdf');
      await file.writeAsBytes([1]);
      final modified = file.lastModifiedSync().millisecondsSinceEpoch;
      final thumb = AppStorage.file('thumbs/321-$modified.png');
      await thumb.parent.create();
      await thumb.writeAsBytes([2, 3, 4]);
      expect(ScoreThumbnails.ready(score), isNull);
      expect(await ScoreThumbnails.of(score), [2, 3, 4]);
      expect(ScoreThumbnails.ready(score), [2, 3, 4]);
      Library.shared.add(
        const Score(id: 322, title: 'Other', file: 'other.pdf'),
      );
      expect(ScoreThumbnails.ready(score), [2, 3, 4]);
      Library.invalidateFiles();
      expect(ScoreThumbnails.ready(score), isNull);
    } finally {
      ScoreThumbnails.enabled = false;
      AppStorage.reset();
      await tmp.delete(recursive: true);
    }
  });
}
