// Collects the frame timings from integration_test/menu_timing_test.dart.
// On a tablet, in profile mode, from a worktree (so it installs beside the
// main app instead of over it). Without --no-dds the test can't read the
// timeline:
//
//   fvm flutter drive --profile --no-dds -d <device> \
//     --driver=test_driver/perf_driver.dart \
//     --target=integration_test/menu_timing_test.dart \
//     --android-project-arg=worktree=<worktree folder>
import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    if (data == null) return;
    await Directory('build').create(recursive: true);
    await File('build/menu_timing.json')
        .writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    stdout.writeln(
      'menu timing (ms): key  frames  missed  build avg/p90/worst  raster avg/p90/worst',
    );
    for (final MapEntry(:key, :value) in data.entries) {
      final s = value as Map<String, dynamic>;
      String ms(String k) => (s[k] as num).toStringAsFixed(1);
      stdout.writeln(
        '$key  ${s['frame_count']}  '
        '${s['missed_frame_build_budget_count']}/'
        '${s['missed_frame_rasterizer_budget_count']}  '
        '${ms('average_frame_build_time_millis')}/'
        '${ms('90th_percentile_frame_build_time_millis')}/'
        '${ms('worst_frame_build_time_millis')}  '
        '${ms('average_frame_rasterizer_time_millis')}/'
        '${ms('90th_percentile_frame_rasterizer_time_millis')}/'
        '${ms('worst_frame_rasterizer_time_millis')}',
      );
    }
  },
);
