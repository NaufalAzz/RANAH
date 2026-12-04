import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'device_contact_picker_stub.dart'
    if (dart.library.js_interop) 'device_contact_picker_web.dart'
    as platform;

class DeviceContactPicker {
  bool get supported => kIsWeb
      ? platform.contactPickerSupported
      : defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS;
  Future<Map<String, String>?> pick() async {
    if (!supported)
      throw UnsupportedError(
        'Pemilih kontak tidak tersedia. Tambahkan kontak secara manual.',
      );
    if (kIsWeb) return platform.pickContact();
    final result = await const MethodChannel(
      'ranah/phone_dialer',
    ).invokeMapMethod<String, String>('pickContact');
    return result;
  }
}
