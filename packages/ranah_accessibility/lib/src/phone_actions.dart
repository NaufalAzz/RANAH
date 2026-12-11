import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'phone_number.dart';
import 'contact_repository.dart';
import 'contact_privacy_settings.dart';

Future<void> openPhoneDialer(String input) async {
  final number = normalizePhoneNumber(input);
  if (number == null) throw ArgumentError('Nomor telepon tidak valid.');
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      await const MethodChannel('ranah/phone_dialer')
          .invokeMethod<void>('openDialer', {'number': number})
          .timeout(const Duration(seconds: 5));
      return;
    } on MissingPluginException {
      // Other platforms use their registered tel handler.
    }
  }
  if (!await launchUrl(
    Uri(scheme: 'tel', path: number),
  ).timeout(const Duration(seconds: 5))) {
    throw StateError('Aplikasi telepon tidak tersedia.');
  }
}

Future<void> showPhoneFallback(
  BuildContext context,
  String number, {
  ContactRepository? repository,
}) async {
  if (repository?.restricted == true) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  var copyFailed = false;
  final copied = await showDialog<bool>(
    context: context,
    builder: (context) {
      final dialog = StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: const Color(0xFF163F60),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
          contentTextStyle: const TextStyle(color: Colors.white, fontSize: 16),
          title: const Text('Telepon belum dapat dibuka'),
          content: SelectableText(
            'Gunakan perangkat telepon untuk menghubungi nomor berikut:\n$number'
            '${copyFailed ? '\n\nNomor tidak dapat disalin. Coba lagi.' : ''}',
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF8DE5EC),
              ),
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF8DE5EC),
              ),
              onPressed: () async {
                if (!context.mounted || repository?.restricted == true) return;
                try {
                  await Clipboard.setData(ClipboardData(text: number));
                } catch (_) {
                  if (context.mounted) setState(() => copyFailed = true);
                  return;
                }
                if (context.mounted &&
                    ModalRoute.of(context)?.isCurrent == true) {
                  Navigator.pop(context, true);
                }
              },
              child: const Text('Salin nomor'),
            ),
          ],
        ),
      );
      return repository == null
          ? dialog
          : ContactAccessGuard(repository: repository, child: dialog);
    },
  );
  if (copied == true && messenger?.mounted == true) {
    messenger!.showSnackBar(const SnackBar(content: Text('Nomor disalin.')));
  }
}

Future<void> confirmContactDial(
  BuildContext context, {
  required String name,
  required List<String> numbers,
  String source = '',
  Future<void> Function(String)? dialer,
  ContactRepository? repository,
  bool Function()? canDial,
}) async {
  if (repository?.restricted == true) return;
  final valid = numbers
      .map(normalizePhoneNumber)
      .whereType<String>()
      .toSet()
      .toList();
  final selected = await showDialog<String>(
    context: context,
    builder: (context) {
      final dialog = AlertDialog(
        backgroundColor: const Color(0xFF163F60),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 16),
        title: Text('Hubungi $name?'),
        content: SingleChildScrollView(
          child: Text(
            'Aplikasi telepon akan dibuka. Anda menentukan kapan panggilan dimulai.\n\n$source',
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF8DE5EC),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          for (final number in valid)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8DE5EC),
                foregroundColor: const Color(0xFF0C2B45),
              ),
              onPressed: () {
                if (!context.mounted ||
                    repository?.restricted == true ||
                    (canDial != null && !canDial()))
                  return;
                Navigator.pop(context, number);
              },
              child: Text('Buka Telepon $number'),
            ),
        ],
      );
      return repository == null
          ? dialog
          : ContactAccessGuard(repository: repository, child: dialog);
    },
  );
  if (selected == null || !context.mounted || repository?.restricted == true) {
    return;
  }
  if (canDial != null && !canDial()) return;
  try {
    await (dialer ?? openPhoneDialer)(selected);
  } catch (_) {
    if (canDial != null && !canDial()) return;
    if (context.mounted)
      await showPhoneFallback(context, selected, repository: repository);
  }
}
