import 'dart:math';

abstract final class ComplaintValidation {
  static String? name(String? value) => text(value, 'Nama pelapor', 150);
  static String? location(String? value) => text(value, 'Lokasi kejadian', 255);

  static String? description(String? value) {
    final error = text(value, 'Deskripsi kejadian', 10000);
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
