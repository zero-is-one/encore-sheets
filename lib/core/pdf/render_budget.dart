import 'dart:io';
import 'dart:math' as math;

/// Conservative on small devices. Limit initial speculation by both screen
/// pixel count and physical memory when Android exposes it.
class RenderBudget {
  RenderBudget(int pixels, {int? memoryMiB})
    : ceiling = limit(pixels, memoryMiB),
      bytes = limit(pixels, memoryMiB);

  static int limit(int pixels, int? memoryMiB) {
    final screen = (pixels * 4 * 16).clamp(96 << 20, 256 << 20);
    return memoryMiB == null
        ? screen
        : math.min(screen, (memoryMiB ~/ 24).clamp(64, 256) << 20);
  }

  static Future<int?> androidMemory() async {
    if (!Platform.isAndroid) return null;
    try {
      final info = await File('/proc/meminfo').readAsString();
      final kb = RegExp(r'MemTotal:\s+(\d+)').firstMatch(info)?[1];
      return kb == null ? null : int.parse(kb) ~/ 1024;
    } on IOException {
      return null;
    }
  }

  final int ceiling;
  int bytes;
  int squeeze = 0;
  Duration? _next;

  void pressure(Duration now) {
    squeeze = math.min(2, squeeze + 1);
    bytes = math.max(32 << 20, bytes * 3 ~/ 4);
    _next = now + const Duration(minutes: 5);
  }

  void recover(Duration now) {
    if (_next == null || now < _next!) return;
    bytes = math.min(ceiling, bytes + (16 << 20));
    squeeze = math.max(0, squeeze - 1);
    _next = bytes == ceiling && squeeze == 0
        ? null
        : now + const Duration(minutes: 5);
  }

  // Keep room for both the render buffer and its display image.
  static int reservation(int width, double heightOverWidth) =>
      (width * width * heightOverWidth * 8).ceil();

  static int retryWidth(int width, int attempt) =>
      math.max(1, width >> attempt);
}
