import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('page alignment is saved, read back and reset', () {
    final g = GeneralSettings()..pageAlign = PageAlign.top;
    final read = GeneralSettings()..fromJson(g.toJson());
    expect(read.pageAlign, PageAlign.top);

    // Older saves have no key: pages stay centred.
    expect((GeneralSettings()..fromJson({})).pageAlign, PageAlign.center);

    read.reset();
    expect(read.pageAlign, PageAlign.center);
  });

  test('each alignment places a page and a two-page spread alike', () {
    expect(PageAlign.top.alignment, Alignment.topCenter);
    expect(PageAlign.top.cross, CrossAxisAlignment.start);
    expect(PageAlign.bottom.alignment, Alignment.bottomCenter);
    expect(PageAlign.bottom.cross, CrossAxisAlignment.end);
  });
}
