import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/src/device_contact_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test(
      'selected contact uses opt-in platform channel on $platform',
      () async {
        debugDefaultTargetPlatformOverride = platform;
        const channel = MethodChannel('ranah/phone_dialer');
        final methods = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              methods.add(call.method);
              return {'name': 'Kontak pilihan', 'number': '+6281234567890'};
            });
        addTearDown(() {
          debugDefaultTargetPlatformOverride = null;
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });
        final picker = DeviceContactPicker();
        expect(picker.supported, isTrue);
        expect(await picker.pick(), {
          'name': 'Kontak pilihan',
          'number': '+6281234567890',
        });
        expect(methods, ['pickContact']);
      },
    );
  }
  test(
    'unsupported platform keeps manual entry without accessing contacts',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      expect(DeviceContactPicker().supported, isFalse);
      await expectLater(DeviceContactPicker().pick(), throwsUnsupportedError);
    },
  );
  test('cancelled contact picker returns no data', () async {
    const channel = MethodChannel('ranah/phone_dialer');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    expect(await DeviceContactPicker().pick(), isNull);
  });
}
