import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

void main() {
  final navigation = <String, VoiceDestination>{
    'buka beranda': VoiceDestination.home,
    'tolong buka panduan': VoiceDestination.guide,
    'bisa tampilkan peta sekarang': VoiceDestination.map,
    'aktivitas gunung': VoiceDestination.activity,
    'status gunung api': VoiceDestination.activity,
    'buka berita': VoiceDestination.news,
    'berita gunung api': VoiceDestination.news,
    'notifikasi': VoiceDestination.notifications,
    'buka menu': VoiceDestination.menu,
    'bukan peta, buka berita': VoiceDestination.news,
    'tidak perlu berita, buka peta': VoiceDestination.map,
    'bukan peta buka berita': VoiceDestination.news,
    'jangan telepon ibu, buka beranda': VoiceDestination.home,
    'kembali ke home': VoiceDestination.home,
  };
  for (final entry in navigation.entries) {
    test('navigation: ${entry.key}', () {
      final intent = resolveVoiceIntent(entry.key);
      expect(intent.type, VoiceIntentType.navigate);
      expect(intent.destinations, [entry.value]);
    });
  }
  for (final text in [
    'batalkan peta',
    'batal',
    'jangan telepon ibu',
    'tidak',
    'bukan mama',
  ]) {
    test(
      'cancel: $text',
      () => expect(resolveVoiceIntent(text).type, VoiceIntentType.cancelCall),
    );
  }
  for (final text in [
    'ya telepon',
    'iya',
    'ya, telepon',
    'konfirmasi',
    'lanjutkan panggilan',
  ]) {
    test(
      'confirmation: $text',
      () => expect(resolveVoiceIntent(text).type, VoiceIntentType.confirmCall),
    );
  }
  test('contact names and aliases become a query, never an immediate call', () {
    for (final entry in {
      'telepon ibu': 'ibu',
      'tolong hubungi mama': 'mama',
      'telfon bunda sekarang': 'bunda',
    }.entries) {
      final intent = resolveVoiceIntent(entry.key);
      expect(intent.type, VoiceIntentType.callContact);
      expect(intent.query, entry.value);
      expect(intent.destinations, isEmpty);
    }
    expect(
      resolveVoiceIntent('panggil BPBD').type,
      VoiceIntentType.callEmergency,
    );
    expect(resolveVoiceIntent('cari kontak ibu').query, 'ibu');
    expect(
      resolveVoiceIntent('cari nomor ibu').type,
      VoiceIntentType.findContact,
    );
    expect(resolveVoiceIntent('cari mama').query, 'mama');
    expect(
      resolveVoiceIntent('kontak darurat').type,
      VoiceIntentType.showContacts,
    );
  });
  test('back, ambiguity and unknown remain distinct', () {
    expect(resolveVoiceIntent('kembali').type, VoiceIntentType.goBack);
    expect(resolveVoiceIntent('gunung').destinations, hasLength(4));
    expect(resolveVoiceIntent('evakuasi').destinations, hasLength(2));
    expect(resolveVoiceIntent('buka pengaturan').type, VoiceIntentType.unknown);
    expect(resolveVoiceIntent('petani').type, VoiceIntentType.unknown);
    expect(
      resolveVoiceIntent('ya telepon ibu').type,
      VoiceIntentType.callContact,
    );
  });
}
