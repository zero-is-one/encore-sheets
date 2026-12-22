import 'dart:io';

import 'package:encore_sheets/core/device_id.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('device_id_test');
    await AppStorage.init(dir: dir);
    DeviceId.forget();
  });

  tearDown(() async {
    await AppStorage.flush();
    AppStorage.reset();
    DeviceId.forget();
    await dir.delete(recursive: true);
  });

  test('an id is kept until it turns up on other hardware', () {
    // Made before the hardware was noted.
    AppStorage.write('device', {'id': 'mine'});
    DeviceId.settle(null);
    expect(DeviceId.current, 'mine');
    DeviceId.settle('ipad-1');
    expect(DeviceId.current, 'mine');

    // The next launch, on the same one.
    DeviceId.forget();
    DeviceId.settle('ipad-1');
    expect(DeviceId.current, 'mine');

    // Restored onto another.
    DeviceId.forget();
    DeviceId.settle('ipad-2');
    final other = DeviceId.current;
    expect(other, isNot('mine'));
    DeviceId.forget();
    DeviceId.settle('ipad-2');
    expect(DeviceId.current, other);
  });
}
