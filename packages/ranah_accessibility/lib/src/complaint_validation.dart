import 'dart:math';

import 'package:flutter/foundation.dart';

const ranahComplaintsEnabled = bool.fromEnvironment(
  'RANAH_COMPLAINTS_ENABLED',
  defaultValue: !kReleaseMode,
);

abstract final class ComplaintValidation {
  static String? name(String? value) => text(value, 'Nama pelapor', 150);
  static String? location(String? value) =>
      text(value, 'Halaman atau fitur', 255);

  static String? description(String? value) {
    final error = text(value, 'Deskripsi masalah', 10000);
    if (error != null) return error;
    return value!.trim().runes.length < 10
        ? 'Deskripsi minimal 10 karakter.'
        : null;
  }

  static String? phone(String? value) {
    final text = (value ?? '').trim();
    if (text.length > 30 ||
        !RegExp(r'^\+?[0-9][0-9\s().-]*$').hasMatch(text) ||
        text.replaceAll(RegExp(r'\D'), '').length < 8) {
      return 'Masukkan nomor telepon yang valid.';
    }
    return null;
  }

  // Email boleh kosong bila telepon terisi; server: required_without:nomor_telepon.
  static String? email(String? value, {bool required = true}) {
    final address = (value ?? '').trim();
    if (address.isEmpty) {
      return required ? 'Email pelapor wajib diisi.' : null;
    }
    if (address.length > 254 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(address)) {
      return 'Masukkan alamat email yang valid.';
    }
    return null;
  }

  static bool hasText(String? value) => (value ?? '').trim().isNotEmpty;

  static String rateLimitMessage(String? retryAfter) {
    final seconds = int.tryParse(retryAfter ?? '') ?? 0;
    if (seconds <= 0) {
      return 'Batas pengiriman tercapai. Isian tetap tersimpan; coba lagi nanti.';
    }
    final minutes = (seconds / 60).ceil();
    return 'Batas pengiriman tercapai. Isian tetap tersimpan; coba lagi dalam $minutes menit.';
  }

  static String? text(String? value, String label, int maximum) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return '$label wajib diisi.';
    if (text.runes.length > maximum)
      return '$label maksimal $maximum karakter.';
    return null;
  }
}

// Keep the same key when retrying an uncertain submission with unchanged data.
class ComplaintAttempt {
  String? _fingerprint;
  String? _key;

  String keyFor(String fingerprint) {
    if (_fingerprint != fingerprint) {
      _fingerprint = fingerprint;
      final random = Random.secure();
      _key = List.generate(
        32,
        (_) => random.nextInt(16).toRadixString(16),
      ).join();
    }
    return _key!;
  }

  void complete() {
    _fingerprint = null;
    _key = null;
  }
}
