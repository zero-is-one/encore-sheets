import 'package:encore_sheets/core/pdf/render_budget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pressure reduces speculation and recovery is gradual and bounded', () {
    final budget = RenderBudget(4096000, memoryMiB: 3072);
    expect(budget.bytes, 128 << 20);
    budget.pressure(Duration.zero);
    expect(budget.bytes, 96 << 20);
    expect(budget.squeeze, 1);
    budget.recover(const Duration(minutes: 4));
    expect(budget.bytes, 96 << 20);
    budget.recover(const Duration(minutes: 5));
    expect(budget.bytes, 112 << 20);
    expect(budget.squeeze, 0);
    budget.recover(const Duration(minutes: 10));
    expect(budget.bytes, budget.ceiling);
  });

  test('reserves temporary and display buffers, then reduces retry size', () {
    expect(RenderBudget.reservation(2000, 1.5), 48000000);
    expect(RenderBudget.retryWidth(2000, 1), 1000);
    expect(RenderBudget.retryWidth(2000, 2), 500);
  });
}
