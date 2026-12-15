import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

void main() {
  for (final phone in ['12345678', '+62 812-3456-7890', '(invalid)']) {
    test('phone format $phone', () {
      expect(
        ComplaintValidation.phone(phone),
        phone == '(invalid)' ? isNotNull : isNull,
      );
    });
  }
  for (final phone in [
    '',
    '1234567',
    'abc08123456789',
    '0812+3456789',
    '+().-',
    '1' * 31,
  ]) {
    test('rejects invalid phone $phone', () {
      expect(
        ComplaintValidation.phone(phone),
        'Masukkan nomor telepon yang valid.',
      );
    });
  }
  test('names and locations use database length boundaries', () {
    expect(ComplaintValidation.name('   '), 'Nama pelapor wajib diisi.');
    expect(ComplaintValidation.name('a' * 150), isNull);
    expect(
      ComplaintValidation.name('a' * 151),
      'Nama pelapor maksimal 150 karakter.',
    );
    expect(ComplaintValidation.location('a' * 255), isNull);
    expect(
      ComplaintValidation.location('a' * 256),
      'Halaman atau fitur maksimal 255 karakter.',
    );
  });
  test('description boundaries include trimmed input and Unicode', () {
    expect(
      ComplaintValidation.description(' '),
      'Deskripsi masalah wajib diisi.',
    );
    expect(
      ComplaintValidation.description(' 123456789 '),
      'Deskripsi minimal 10 karakter.',
    );
    expect(ComplaintValidation.description('a' * 10), isNull);
    expect(ComplaintValidation.description('a' * 10000), isNull);
    expect(ComplaintValidation.description('a' * 10001), isNotNull);
    expect(ComplaintValidation.name('🌋' * 150), isNull);
  });
  test('email is optional when a phone number is provided', () {
    expect(ComplaintValidation.email(''), 'Email pelapor wajib diisi.');
    expect(ComplaintValidation.email('', required: false), isNull);
    expect(
      ComplaintValidation.email('bukan-email', required: false),
      'Masukkan alamat email yang valid.',
    );
    expect(
      ComplaintValidation.email('warga@contoh.id', required: false),
      isNull,
    );
    expect(ComplaintValidation.hasText(' 0812 3456 7890 '), isTrue);
    expect(ComplaintValidation.hasText('   '), isFalse);
  });
  test('retry key stays stable until data changes or success is confirmed', () {
    final attempt = ComplaintAttempt();
    final first = attempt.keyFor('draft');
    expect(first, matches(RegExp(r'^[a-f0-9]{32}$')));
    expect(attempt.keyFor('draft'), first);
    final changed = attempt.keyFor('changed');
    expect(changed, isNot(first));
    attempt.complete();
    expect(attempt.keyFor('changed'), isNot(changed));
  });
}
