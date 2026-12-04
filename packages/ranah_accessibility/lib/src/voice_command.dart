enum VoiceDestination {
  home('Beranda'),
  guide('Panduan'),
  map('Peta'),
  activity('Aktivitas Gunung'),
  contacts('Kontak Darurat'),
  news('Berita'),
  notifications('Notifikasi'),
  menu('Menu');

  const VoiceDestination(this.label);
  final String label;

  String get description => switch (this) {
    home => 'Kembali ke halaman awal RANAH',
    guide => 'Panduan mitigasi dan keselamatan gunung api',
    map => 'Peta, lokasi, dan kawasan rawan gunung api',
    activity => 'Laporan dan tingkat aktivitas gunung api',
    contacts => 'Nomor layanan bantuan dan pengaduan',
    news => 'Berita dan informasi, termasuk gunung api',
    notifications => 'Pemberitahuan dan peringatan yang tersedia',
    menu => 'Daftar layanan RANAH',
  };
}

/// Match whole keywords anywhere in a final utterance, ignoring filler words.
/// Collect every matching destination once; shared keywords remain ambiguous.
List<VoiceDestination> _navigationMatches(String utterance) {
  final command = utterance
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (command.isEmpty ||
      RegExp(r'\b(jangan|jgn|tidak|batal)\b').hasMatch(command))
    return [];
  final words = command.split(' ').toSet();
  if (RegExp(
    r'\b(aktivitas|status|laporan|informasi) gunung(?: api)?\b',
  ).hasMatch(command)) {
    return [VoiceDestination.activity];
  }
  if (RegExp(r'\bberita (?:gunung|erupsi)\b').hasMatch(command))
    return [VoiceDestination.news];
  const keywords = <VoiceDestination, String>{
    VoiceDestination.activity:
        'gunung api aktivitas status laporan informasi info vulkanik',
    VoiceDestination.map:
        'peta lokasi zona kawasan rawan gunung api evakuasi jalur rute',
    VoiceDestination.guide:
        'panduan mitigasi petunjuk keselamatan erupsi gunung api evakuasi',
    VoiceDestination.news: 'berita informasi info artikel gunung api erupsi',
    VoiceDestination.contacts:
        'kontak darurat telepon nomor petugas bantuan pengaduan',
    VoiceDestination.notifications: 'notifikasi pemberitahuan peringatan',
    VoiceDestination.home: 'beranda awal home',
    VoiceDestination.menu: 'menu layanan',
  };
  final results = [
    for (final entry in keywords.entries)
      if (entry.value.split(' ').any(words.contains)) entry.key,
  ];
  // “Menu” often introduces a feature name, e.g. “buka menu kontak”.
  // Keep it as a destination only when no specific feature was requested.
  if (results.length > 1 &&
      words.contains('menu') &&
      !words.contains('layanan')) {
    results.remove(VoiceDestination.menu);
  }
  return results;
}

enum VoiceIntentType {
  navigate,
  goBack,
  findContact,
  callContact,
  callEmergency,
  showContacts,
  confirmCall,
  cancelCall,
  unknown,
}

class VoiceIntent {
  const VoiceIntent(this.type, {this.destinations = const [], this.query = ''});
  final VoiceIntentType type;
  final List<VoiceDestination> destinations;
  final String query;
}

VoiceIntent resolveVoiceIntent(String utterance) {
  var text = utterance
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\s,+]'), ' ')
      .replaceAll(
        RegExp(
          r'\b(telfon|telpon|menelepon|menelpon|nelpon|hubungi|panggil)\b',
        ),
        'telepon',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (text.isEmpty) return const VoiceIntent(VoiceIntentType.unknown);
  text = text.replaceFirstMapped(
    RegExp(r'^(ya|iya|oke),\s*'),
    (m) => '${m[1]} ',
  );
  // A correction must contain a new explicit action, never just a contact name.
  final clauses = text.split(RegExp(r',|\b(?:tapi|tetapi|melainkan)\b'));
  if (clauses.length > 1) {
    final correction = clauses.last.trim();
    if (RegExp(
      r'^(?:tolong |sebenarnya )?(?:buka|tampilkan|telepon|cari|kembali)\b',
    ).hasMatch(correction))
      text = correction;
  }
  final correction = RegExp(
    r'\b(?:bukan|tidak perlu)\s+.+?\s+((?:buka|tampilkan|telepon|cari)\s+.+)$',
  ).firstMatch(text);
  if (correction != null) text = correction.group(1)!;
  if (RegExp(
    r'\b(?:jangan|jgn|tidak|bukan|batal|batalkan|stop|hentikan)\b',
  ).hasMatch(text)) {
    return const VoiceIntent(VoiceIntentType.cancelCall);
  }
  if (RegExp(
        r'^(?:ya|iya|oke|konfirmasi)(?:\s+(?:telepon|lanjutkan|panggilan|sekarang|saja))*$',
      ).hasMatch(text) ||
      text == 'lanjutkan panggilan')
    return const VoiceIntent(VoiceIntentType.confirmCall);
  if (RegExp(r'\b(?:kembali|mundur)\b').hasMatch(text) &&
      !RegExp(r'\b(?:beranda|home|awal)\b').hasMatch(text)) {
    return const VoiceIntent(VoiceIntentType.goBack);
  }
  String cleanQuery(String value) => value
      .replaceAll(RegExp(r'^(?:ke |kontak |nomor |bantuan )+'), '')
      .replaceAll(RegExp(r'\s+(?:sekarang|dong|ya|tolong|saja)$'), '')
      .trim();
  final call = RegExp(r'\btelepon\s+(.+)$').firstMatch(text);
  if (call != null) {
    final query = cleanQuery(call.group(1)!);
    if (query.isNotEmpty)
      return VoiceIntent(
        RegExp(
              r'\b(?:darurat|polisi|ambulans|pemadam|bpbd|bnpb|basarnas|sar)\b',
            ).hasMatch(query)
            ? VoiceIntentType.callEmergency
            : VoiceIntentType.callContact,
        query: query,
      );
  }
  final find = RegExp(
    r'\b(?:cari|carikan|temukan)\s+(?:kontak|nomor)\s+(.+)$',
  ).firstMatch(text);
  if (find != null)
    return VoiceIntent(
      VoiceIntentType.findContact,
      query: cleanQuery(find.group(1)!),
    );
  final destinations = _navigationMatches(text);
  final nameSearch = RegExp(
    r'\b(?:cari|carikan|temukan)\s+(.+)$',
  ).firstMatch(text);
  if (nameSearch != null && destinations.isEmpty) {
    return VoiceIntent(
      VoiceIntentType.findContact,
      query: cleanQuery(nameSearch.group(1)!),
    );
  }
  if (destinations.length == 1 &&
      destinations.single == VoiceDestination.contacts) {
    return const VoiceIntent(
      VoiceIntentType.showContacts,
      destinations: [VoiceDestination.contacts],
    );
  }
  return VoiceIntent(
    destinations.isEmpty ? VoiceIntentType.unknown : VoiceIntentType.navigate,
    destinations: destinations,
  );
}

/// Legacy callers still receive navigation choices, never a phone action.
List<VoiceDestination> resolveVoiceCommand(String utterance) {
  final intent = resolveVoiceIntent(utterance);
  if (intent.type == VoiceIntentType.callContact ||
      intent.type == VoiceIntentType.callEmergency ||
      intent.type == VoiceIntentType.findContact)
    return [VoiceDestination.contacts];
  return intent.destinations;
}
