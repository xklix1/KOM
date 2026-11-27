import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:kom/core/utils/uuid_generator.dart';

abstract class DeviceIdentityService {
  Future<String> getOrCreateDeviceId();
}

class SecureDeviceIdentityService implements DeviceIdentityService {
  SecureDeviceIdentityService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _deviceIdStorageKey = 'kom_device_id';

  final FlutterSecureStorage _storage;

  @override
  Future<String> getOrCreateDeviceId() async {
    final String? existing = await _storage.read(key: _deviceIdStorageKey);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing.trim();
    }
    final String generated = UuidGenerator.v4();
    await _storage.write(key: _deviceIdStorageKey, value: generated);
    return generated;
  }
}

final Provider<DeviceIdentityService> deviceIdentityServiceProvider =
    Provider<DeviceIdentityService>(
  (Ref ref) => SecureDeviceIdentityService(),
);
