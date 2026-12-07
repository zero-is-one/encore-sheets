import 'package:encore_sheets/core/l10n/no_runt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('joins the last two words with a no-break space', () {
    expect(noRunt('Start by importing a score'), 'Start by importing a score');
  });

  test('leaves short or unspaced text alone', () {
    expect(noRunt('Import'), 'Import');
    expect(noRunt('Import now'), 'Import now');
    expect(noRunt('从导入乐谱开始'), '从导入乐谱开始');
  });
}
