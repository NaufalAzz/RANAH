import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class ContactStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class ContactLockException implements Exception {
  const ContactLockException();
  @override
  String toString() => 'Kontak tambahan terkunci.';
}

class ContactProtectionStatus {
  const ContactProtectionStatus({
    required this.enabled,
    required this.locked,
    required this.supported,
  });
  final bool enabled, locked, supported;
}

abstract interface class ProtectedContactStorage implements ContactStorage {
  Future<ContactProtectionStatus> status();
  Future<bool> authenticate();
  Future<void> setProtection(bool enabled);
  Future<void> lock();
}

class LocalContactStorage implements ContactStorage {
  @override
  Future<String?> read(String key) async =>
      (await SharedPreferences.getInstance()).getString(key);
  @override
  Future<void> write(String key, String value) async {
    if (!await (await SharedPreferences.getInstance()).setString(key, value))
      throw StateError('Kontak tidak dapat disimpan.');
  }
}

ContactStorage defaultContactStorage() =>
    !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)
    ? NativeContactStorage()
    : LocalContactStorage();

class NativeContactStorage implements ProtectedContactStorage {
  NativeContactStorage({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('ranah/contact_vault');
  final MethodChannel _channel;
  Future<T?> _invoke<T>(String method, [Map<String, Object>? args]) => _channel
      .invokeMethod<T>(method, args)
      .timeout(const Duration(seconds: 5));

  @override
  Future<ContactProtectionStatus> status() async {
    final data = await _invoke<Map>('status');
    if (data == null) throw const ContactLockException();
    return ContactProtectionStatus(
      enabled: data['enabled'] == true,
      locked: data['locked'] != false,
      supported: data['supported'] == true,
    );
  }

  @override
  Future<bool> authenticate() async =>
      await _channel.invokeMethod<bool>('authenticate') == true;
  @override
  Future<void> setProtection(bool enabled) =>
      _invoke<void>('setProtection', {'enabled': enabled});
  @override
  Future<void> lock() => _invoke<void>('lock');

  @override
  Future<String?> read(String key) async {
    var secure = await _invoke<String>('read', {'key': key});
    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(key);
    if (secure == null && legacy != null) {
      await write(key, legacy);
      secure = await _invoke<String>('read', {'key': key});
      if (secure != legacy)
        throw StateError('Migrasi kontak belum terverifikasi.');
    }
    // Remove plaintext only after the native store can return the committed value.
    if (secure != null && legacy != null && !await prefs.remove(key)) {
      throw StateError('Pembersihan penyimpanan lama belum berhasil.');
    }
    return secure;
  }

  @override
  Future<void> write(String key, String value) =>
      _invoke<void>('write', {'key': key, 'value': value});
}
