import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'contact_repository.dart';
import 'phone_actions.dart';
import 'phone_number.dart';

enum VoiceCallOutcome { dialer, submitted, uncertain }

class DirectCallStatus {
  const DirectCallStatus({
    this.enabled = false,
    this.supported = false,
    this.permission = 'unavailable',
  });
  final bool enabled, supported;
  final String permission;
}

class DirectVoiceCall extends ChangeNotifier {
  DirectVoiceCall({
    MethodChannel? channel,
    bool? android,
    Future<void> Function(String)? dialer,
  }) : _channel = channel ?? const MethodChannel('ranah/phone_dialer'),
       _android =
           android ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.android),
       _dialer = dialer ?? openPhoneDialer;

  static final instance = DirectVoiceCall();
  final MethodChannel _channel;
  final bool _android;
  final Future<void> Function(String) _dialer;
  DirectCallStatus status = const DirectCallStatus();
  bool get available => _android;

  Future<void> refresh() async {
    if (!_android) return;
    final map = await _channel
        .invokeMapMethod<String, dynamic>('callStatus')
        .timeout(const Duration(seconds: 5));
    status = DirectCallStatus(
      enabled: map?['enabled'] == true,
      supported: map?['supported'] == true,
      permission: map?['permission'] as String? ?? 'unavailable',
    );
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    if (!_android) throw UnsupportedError('Panggilan langsung khusus Android.');
    // Persist off first; a dismissed or failed permission request must never opt in.
    await _channel.invokeMethod<void>('setDirectEnabled', {'enabled': false});
    if (value) {
      await _channel.invokeMethod<String>('requestCallPermission');
      await refresh();
      if (status.supported && status.permission == 'granted') {
        await _channel.invokeMethod<void>('setDirectEnabled', {
          'enabled': true,
        });
      }
    }
    await refresh();
  }

  bool eligible(
    RanahContact contact,
    String number,
    Iterable<RanahContact> contacts,
  ) {
    final normalized = normalizePhoneNumber(number);
    return _android &&
        status.enabled &&
        status.supported &&
        status.permission == 'granted' &&
        !contact.builtIn &&
        contact.category == ContactCategory.personal &&
        normalized != null &&
        RegExp(r'^\+?[0-9]{8,15}$').hasMatch(normalized) &&
        !RegExp(r'^([0-9])\1+$').hasMatch(normalized.replaceAll('+', '')) &&
        !contacts
            .where((c) => c.builtIn || c.category != ContactCategory.personal)
            .expand((c) => c.numbers)
            .map(_comparisonNumber)
            .contains(_comparisonNumber(normalized));
  }

  String? _comparisonNumber(String input) {
    final number = normalizePhoneNumber(input);
    if (number == null) return null;
    if (number.startsWith('00')) return '+${number.substring(2)}';
    if (number.startsWith('0')) return '+62${number.substring(1)}';
    return number;
  }

  Future<VoiceCallOutcome> execute({
    required RanahContact contact,
    required String number,
    required Iterable<RanahContact> contacts,
    required bool allowDirect,
    required String requestId,
    bool Function()? canProceed,
    VoidCallback? onLocked,
  }) async {
    if (canProceed != null && !canProceed()) throw const ContactLockException();
    if (normalizePhoneNumber(number) == null)
      throw ArgumentError('Nomor tidak valid.');
    if (!allowDirect || !eligible(contact, number, contacts)) {
      await _dialer(number);
      return VoiceCallOutcome.dialer;
    }
    try {
      final result = await _channel
          .invokeMethod<String>('callDirect', {
            'number': normalizePhoneNumber(number),
            'requestId': requestId,
            'personal':
                contact.category == ContactCategory.personal &&
                !contact.builtIn,
          })
          .timeout(const Duration(seconds: 5));
      if (result == 'submitted') return VoiceCallOutcome.submitted;
      if (result == 'locked') {
        onLocked?.call();
        return VoiceCallOutcome.uncertain;
      }
      if (result != 'safeFallback') return VoiceCallOutcome.uncertain;
    } on MissingPluginException {
      // No registered native method means no call was submitted.
    } catch (_) {
      // A lost platform response can arrive after Android accepted the call.
      return VoiceCallOutcome.uncertain;
    }
    if (canProceed != null && !canProceed()) throw const ContactLockException();
    await _dialer(number);
    return VoiceCallOutcome.dialer;
  }
}
