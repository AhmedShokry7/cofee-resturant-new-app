import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Stable, non-secret identifier for assigning this POS installation to an EGS.
class PosDeviceIdentity {
  PosDeviceIdentity._();

  static const _storageKey = 'admin_pos_device_reference_v1';
  static Future<String>? _pending;

  static Future<String> current() {
    return _pending ??= _readOrCreate();
  }

  static Future<String> _readOrCreate() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final existing = preferences.getString(_storageKey)?.trim();
      if (existing != null &&
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ).hasMatch(existing)) {
        return existing;
      }
      final value = _newUuid();
      if (!await preferences.setString(_storageKey, value)) {
        throw StateError('pos_device_identity_not_persisted');
      }
      return value;
    } catch (_) {
      _pending = null;
      rethrow;
    }
  }

  static String _newUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
