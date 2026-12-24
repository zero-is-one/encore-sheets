import 'package:encore_sheets/core/net/reachable_address.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a nearby device is reached by its IPv4 address, wherever listed', () {
    expect(
      reachableAddress(['fe80::1c2d:3e4f%en0', 'fd00::12', '192.168.1.24']),
      '192.168.1.24',
    );
    expect(reachableAddress(['192.168.1.24', 'fd00::12']), '192.168.1.24');
    expect(reachableAddress(['fd00::12']), 'fd00::12');
    expect(reachableAddress([]), isNull);
  });
}
