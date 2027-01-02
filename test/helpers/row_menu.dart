import 'package:encore_sheets/features/reader/browse/score_list_row.dart';
import 'package:encore_sheets/features/reader/browse/setlist_list_row.dart';
import 'package:flutter_test/flutter_test.dart';

/// The ⋯ button of the score or setlist row that says [text].
Finder rowMenuButton(String text) => find
    .descendant(
      of: find.ancestor(
        of: find.text(text),
        matching: find.byWidgetPredicate(
          (w) => w is ScoreListRow || w is SetlistListRow,
        ),
      ),
      matching: find.byTooltip('More'),
    )
    .first;
