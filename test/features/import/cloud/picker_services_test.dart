import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/picker_services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('finds each sync app on Windows by what it leaves behind', () {
    final present = {
      r'C:\Users\a\AppData\Local\Google\DriveFS',
      r'C:\Users\a\AppData\Roaming\Dropbox\info.json',
      r'C:\Users\a\iCloudDrive',
    };
    final found = PickerServices.windows({
      'LOCALAPPDATA': r'C:\Users\a\AppData\Local',
      'APPDATA': r'C:\Users\a\AppData\Roaming',
      'USERPROFILE': r'C:\Users\a',
      'OneDrive': r'C:\Users\a\OneDrive',
    }, exists: present.contains);

    expect(found.services.toList(), [
      CloudService.googleDrive,
      CloudService.dropbox,
      CloudService.oneDrive,
      CloudService.iCloudDrive,
    ]);
    expect(found.others, isFalse);
  });

  test('finds nothing without the sync apps', () {
    final found = PickerServices.windows({
      'LOCALAPPDATA': r'C:\Users\a\AppData\Local',
      'USERPROFILE': r'C:\Users\a',
    }, exists: (_) => false);
    expect(found.isEmpty, isTrue);
  });

  test('knows the Android apps by package', () {
    expect(PickerServices.androidPackages.values.toSet(), {
      CloudService.googleDrive,
      CloudService.dropbox,
      CloudService.oneDrive,
    });
  });
}
