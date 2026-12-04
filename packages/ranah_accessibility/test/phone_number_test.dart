import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final available in [true, false]) {
    test(
      'iOS requests a tel handler and reports availability: $available',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        const channel = MethodChannel('plugins.flutter.io/url_launcher');
        final urls = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              expect(call.method, 'launch');
              urls.add(call.arguments['url'] as String);
              return available;
            });
        addTearDown(() {
          debugDefaultTargetPlatformOverride = null;
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
        });
        if (available) {
          await openPhoneDialer('+62 812-3456-7890');
        } else {
          await expectLater(
            openPhoneDialer('+62 812-3456-7890'),
            throwsStateError,
          );
        }
        expect(urls, ['tel:+6281234567890']);
      },
    );
  }
  final cases = {
    '117': '117',
    '112': '112',
    '0751778775': '0751778775',
    '0812 3456-7890': '081234567890',
    '+62 (812) 3456-7890': '+6281234567890',
    '+1 (202) 555-0123': '+12025550123',
  };
  for (final entry in cases.entries) {
    test(
      'normalization preserves destination: ${entry.key}',
      () => expect(normalizePhoneNumber(entry.key), entry.value),
    );
  }
  for (final input in [
    '',
    '12',
    '+00123456789',
    '1234567890123456',
    '117;123',
    '117#',
    '*123#',
    'tel:117',
    'abc117',
    '++62812345678',
  ]) {
    test(
      'rejects malformed or executable dial target: $input',
      () => expect(normalizePhoneNumber(input), isNull),
    );
  }
  test(
    'dialer channel receives normalized long number without placing a call',
    () async {
      const channel = MethodChannel('ranah/phone_dialer');
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await openPhoneDialer('+62 812-3456-7890');
      expect(calls.single.method, 'openDialer');
      expect(calls.single.arguments, {'number': '+6281234567890'});
      await expectLater(openPhoneDialer('117;123'), throwsArgumentError);
      expect(calls, hasLength(1));
    },
  );
}
