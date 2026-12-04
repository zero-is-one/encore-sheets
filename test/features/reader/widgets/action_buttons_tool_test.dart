import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/features/reader/widgets/reader_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _en = lookupAppLocalizations(const Locale('en'));

void main() {
  test('searching "links" or "buttons" finds Links & Buttons', () {
    expect(toolMatches(ReaderTool.actionButtons, 'links', _en), isTrue);
    expect(toolMatches(ReaderTool.actionButtons, 'Button', _en), isTrue);
    expect(toolMatches(ReaderTool.actionButtons, 'action', _en), isTrue);
    expect(toolMatches(ReaderTool.crop, 'links', _en), isFalse);
  });

  test('Links and Buttons pinned before the merge pin Links & Buttons', () {
    pinnedToolsFromJson(['links', 'piano', 'buttons']);
    expect(pinnedTools.value, [ReaderTool.actionButtons, ReaderTool.piano]);
  });
}
