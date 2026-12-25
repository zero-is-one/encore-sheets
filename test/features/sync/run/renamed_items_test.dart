import 'dart:convert';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_folder.dart';
import 'package:flutter/painting.dart' show Color, Offset;
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Things told apart by their place among others of one name, or by the page
/// they lead to, once those others or that page are gone.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  ScoreMarks marks() => ScoreMarks.of(d.score.id);

  void bookmark(String title, int page) => marks()
    ..bookmarks.add(
      Bookmark(title: title, start: page, color: const Color(0xFF00FF00)),
    )
    ..changed();

  /// Page [order] as the page editor leaves the score.
  Future<void> pages(List<int> order) async {
    await d.repage(d.score, Devices.music(97), order: order);
    ScoreInk.of(d.score.id).remapPages(order);
    marks().remapPages(order, had: 3);
  }

  /// Devices a and b with one score, as [first] leaves it.
  Future<void> onBoth([void Function()? first]) async {
    await d.on('a');
    await d.import();
    first?.call();
    await d.sync();
    await d.on('b');
    await d.sync();
  }

  /// Both sync until they must have the same, and have as many bookmarks
  /// as [left].
  Future<void> settles({int? left}) async {
    for (final name in ['a', 'b', 'b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
    }
    for (final name in ['a', 'b']) {
      await d.on(name);
      final s = await d.sync();
      expect(s.report?.here ?? 0, 0, reason: name);
      expect(s.report?.there ?? 0, 0, reason: name);
      if (left != null) expect(marks().bookmarks, hasLength(left));
    }
  }

  test('a button to a page deleted on another device', () async {
    await onBoth();
    await d.on('a');
    marks()
      ..buttons.add(
        PageButton(
          page: 0,
          at: const Offset(.5, .5),
          label: 'Page 2',
          action: ButtonAction.page,
          value: '2',
        ),
      )
      ..changed();
    await d.on('b');
    await pages([0, 2]);
    await settles();
    expect(marks().buttons, hasLength(1));
  });

  test('a second bookmark of one title, the first deleted there', () async {
    await onBoth(() => bookmark('Solo', 0));
    await d.on('a');
    bookmark('Solo', 2);
    await d.on('b');
    marks()
      ..bookmarks.clear()
      ..changed();
    await settles(left: 1);
    expect(marks().bookmarks.single.start, 2);
  });

  test(
    'two bookmarks of one title deleted, the second changed since',
    () async {
      await onBoth(() {
        bookmark('Solo', 0);
        bookmark('Solo', 2);
      });
      marks()
        ..bookmarks.clear()
        ..changed();
      await d.on('a');
      marks()
        ..bookmarks.last.color = const Color(0xFF0000FF)
        ..changed();
      await settles(left: 1);
    },
  );

  test('a second bookmark of one title, the first on a page deleted '
      'there', () async {
    await onBoth(() => bookmark('Solo', 1));
    await d.on('a');
    bookmark('Solo', 0);
    await d.on('b');
    await pages([0, 2]);
    await settles(left: 1);
  });

  Future<void> twiceInSetlist() async {
    await onBoth(
      () => d.lib.saveSetlist(
        Setlist(id: '', name: 'Gig', meta: '', scoreIds: [d.score.id]),
      ),
    );
    await d.on('a');
    final list = d.lib.setlists.single;
    d.lib.saveSetlist(list.copyWith(scoreIds: [d.score.id, d.score.id]));
    await d.on('b');
    d.lib.removeFromSetlist(d.lib.setlists.single.id, d.score.id);
  }

  test('a score put in a setlist again, and taken out there', () async {
    await twiceInSetlist();
    await settles();
    expect(d.lib.setlists.single.scoreIds, [d.score.id]);
  });

  test('a folder that tells of what is not there is put right', () async {
    await onBoth(() => bookmark('Solo', 0));
    await d.on('a');
    d.lib.saveSetlist(
      Setlist(id: '', name: 'Gig', meta: '', scoreIds: [d.score.id]),
    );
    await d.sync();
    // As versions before left it.
    final f = d.drive.files[CloudFolder.library]!;
    final j = jsonDecode(utf8.decode(f.bytes)) as Map;
    for (final (kind, name) in [
      ('scores', 'm/bookmarks/t:Solo#2'),
      ('setlists', 'e/${d.score.uid}#2'),
    ]) {
      final all = (j['library'] as Map)[kind] as Map;
      final recs = (all.values.single as Map)['recs'] as Map;
      (recs['i'] as Map)[name] = 'gone';
    }
    d.drive.files[CloudFolder.library] = (
      bytes: Uint8List.fromList(utf8.encode(jsonEncode(j))),
      rev: f.rev,
    );
    await settles(left: 1);
    expect(d.lib.setlists.single.scoreIds, [d.score.id]);
  });
}
