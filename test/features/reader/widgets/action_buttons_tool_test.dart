import 'package:encore_sheets/features/reader/widgets/reader_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Links and Buttons pinned before the merge pin Links & Buttons', () {
    pinnedToolsFromJson(['links', 'piano', 'buttons']);
    expect(pinnedTools.value, [ReaderTool.actionButtons, ReaderTool.piano]);
  });
}
