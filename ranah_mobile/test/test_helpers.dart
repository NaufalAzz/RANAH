import 'package:ranah_mobile/services/internet_status_monitor.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void setUpPhoneMocks() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('ranah/contact_vault'), (
        call,
      ) async {
        if (call.method == 'status') {
          return {'enabled': false, 'locked': false, 'supported': true};
        }
        if (call.method == 'read') return null;
        if (call.method == 'authenticate') return false;
        if (['lock', 'write', 'setProtection'].contains(call.method)) {
          return null;
        }
        throw StateError('Unexpected vault action');
      });
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('ranah/phone_dialer'), (
        call,
      ) async {
        if (call.method == 'callStatus') {
          return {'enabled': false, 'supported': true, 'permission': 'denied'};
        }
        throw StateError('Unexpected telephone action: ${call.method}');
      });
}

InternetStatusMonitor createTestInternetStatusMonitor() =>
    InternetStatusMonitor(
      probe: () async => false,
      interval: const Duration(days: 1),
    );
