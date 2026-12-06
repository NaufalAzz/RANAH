enum VoiceRecognitionProblem {
  permission,
  service,
  languageUnsupported,
  languageUnavailable,
  network,
  microphone,
  timeout,
  initialization,
  noMatch,
  busy,
  unknown,
}

class VoiceRecognitionFailure implements Exception {
  const VoiceRecognitionFailure(this.problem, {this.engineCode});
  final VoiceRecognitionProblem problem;
  final String? engineCode;

  factory VoiceRecognitionFailure.fromCode(String code) {
    final normalized = code.toLowerCase().replaceAll('-', '_');
    final problem = switch (normalized) {
      'error_permission' ||
      'not_allowed' ||
      'service_not_allowed' => VoiceRecognitionProblem.permission,
      'error_language_not_supported' ||
      'language_not_supported' => VoiceRecognitionProblem.languageUnsupported,
      'error_language_unavailable' =>
        VoiceRecognitionProblem.languageUnavailable,
      'error_network' ||
      'error_network_timeout' ||
      'network' => VoiceRecognitionProblem.network,
      'error_audio_error' ||
      'audio_capture' => VoiceRecognitionProblem.microphone,
      'error_speech_timeout' || 'no_speech' => VoiceRecognitionProblem.timeout,
      'error_no_match' || 'nomatch' => VoiceRecognitionProblem.noMatch,
      'error_busy' || 'error_too_many_requests' => VoiceRecognitionProblem.busy,
      'error_server' ||
      'error_server_disconnected' => VoiceRecognitionProblem.service,
      _ => VoiceRecognitionProblem.unknown,
    };
    return VoiceRecognitionFailure(
      problem,
      engineCode: problem == VoiceRecognitionProblem.unknown
          ? 'unknown'
          : normalized,
    );
  }

  String get message => switch (problem) {
    VoiceRecognitionProblem.permission =>
      'Izin mikrofon atau pengenalan suara ditolak. Periksa izin aplikasi atau situs, lalu coba lagi. Navigasi manual tetap tersedia.',
    VoiceRecognitionProblem.service =>
      'Layanan pengenalan suara belum tersedia atau terputus. Aktifkan layanan pengenalan suara pada pengaturan perangkat, lalu coba lagi.',
    VoiceRecognitionProblem.languageUnsupported =>
      'Layanan pengenalan suara menolak permintaan Bahasa Indonesia. Pilih layanan yang mendukung Bahasa Indonesia atau gunakan navigasi manual.',
    VoiceRecognitionProblem.languageUnavailable =>
      'Bahasa Indonesia didukung layanan suara, tetapi belum tersedia saat ini. Periksa paket bahasa dan koneksi pada pengaturan layanan suara, lalu coba lagi.',
    VoiceRecognitionProblem.network =>
      'Koneksi layanan pengenalan suara bermasalah. Periksa internet, lalu coba lagi. Pengenalan offline bergantung layanan dan paket bahasa perangkat.',
    VoiceRecognitionProblem.microphone =>
      'Mikrofon belum dapat digunakan. Periksa akses mikrofon perangkat dan tutup aplikasi lain yang memakainya, lalu coba lagi.',
    VoiceRecognitionProblem.timeout =>
      'Waktu pengenalan suara habis atau belum ada ucapan diterima. Tekan Coba lagi, lalu mulai berbicara setelah mikrofon aktif.',
    VoiceRecognitionProblem.initialization =>
      'Inisialisasi pengenalan suara gagal. Coba lagi atau periksa layanan suara pada pengaturan perangkat. Navigasi manual tetap tersedia.',
    VoiceRecognitionProblem.noMatch =>
      'Ucapan belum dapat dikenali. Coba lagi di tempat lebih tenang atau gunakan navigasi manual.',
    VoiceRecognitionProblem.busy =>
      'Layanan pengenalan suara masih sibuk. Tunggu sebentar, lalu coba lagi.',
    VoiceRecognitionProblem.unknown =>
      'Pengenalan suara mengalami gangguan. Coba lagi atau gunakan navigasi manual.',
  };

  @override
  String toString() => message;
}

String? selectIndonesianVoiceLocale(Iterable<String> locales) {
  String? selected;
  var best = 100;
  for (final actual in locales) {
    final normalized = actual.trim().toLowerCase().replaceAll('_', '-');
    final parts = normalized.split('-');
    if (!RegExp(r'^(id|in)(-[a-z0-9]{2,8})*$').hasMatch(normalized)) continue;
    final rank =
        (parts.skip(1).contains('id') ? 0 : 2) + (parts.first == 'id' ? 0 : 1);
    if (rank < best) {
      selected = actual;
      best = rank;
    }
  }
  return selected;
}
