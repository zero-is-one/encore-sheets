import 'models/item_uid.dart';
import 'storage/app_storage.dart';

/// This device's permanent id (`device.json`), made once: other devices
/// tell it apart by this, whatever it's called.
abstract final class DeviceId {
  static String? _id;

  static String get current {
    if (_id case final id?) return id;
    final saved = AppStorage.read('device')?['id'] as String?;
    if (saved != null && saved.isNotEmpty) return _id = saved;
    final id = newUid();
    AppStorage.write('device', {'id': id});
    return _id = id;
  }
}
