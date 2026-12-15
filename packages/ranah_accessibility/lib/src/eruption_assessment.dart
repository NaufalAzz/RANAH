import 'package:flutter/material.dart';
import 'siaga_guide.dart';
import 'ranah_theme_system.dart';
import 'volcano_reference.dart';

class EruptionKrbFeature {
  const EruptionKrbFeature({
    required this.volcanoName,
    required this.zone,
    this.mapYear,
    this.distanceToBoundaryMeters,
    this.exitBearingDegrees,
  });
  final String volcanoName;
  final String zone;
  final int? mapYear;
  final int? distanceToBoundaryMeters;
  final double? exitBearingDegrees;
}

enum EruptionAssessmentKind { monitor, normalInKrb, noIntersection, unknown }

class EruptionAssessment {
  const EruptionAssessment({
    required this.kind,
    required this.title,
    required this.reason,
    this.guide,
    this.zone,
    this.mapYear,
    this.distanceToBoundaryMeters,
    this.exitBearingDegrees,
  });

  final EruptionAssessmentKind kind;
  final String title;
  final String reason;
  final SiagaGuide? guide;
  final String? zone;
  final int? mapYear;
  final int? distanceToBoundaryMeters;
  final double? exitBearingDegrees;
  bool get showRecommendation => kind == EruptionAssessmentKind.monitor;
  String? get exitHint =>
      exitHintText(distanceToBoundaryMeters, exitBearingDegrees);
}

int? eruptionActivityLevel(String? status) {
  final match = RegExp(
    r'Level\s+(IV|III|II|I)\b',
    caseSensitive: false,
  ).firstMatch(status ?? '');
  return switch (match?.group(1)?.toUpperCase()) {
    'IV' => 4,
    'III' => 3,
    'II' => 2,
    'I' => 1,
    _ => null,
  };
}

Color eruptionActivityColor(String? status) =>
    switch (eruptionActivityLevel(status)) {
      1 => const Color(0xFF16805B),
      2 => const Color(0xFFE9AB16),
      3 => const Color(0xFFE77D25),
      4 => const Color(0xFFD83C47),
      _ => const Color(0xFF778A9C),
    };

class EruptionLevelLegend extends StatelessWidget {
  const EruptionLevelLegend({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 6,
    children: [
      for (final entry in const [
        ('Level I', 'Level I'),
        ('Level II', 'Level II'),
        ('Level III', 'Level III'),
        ('Level IV', 'Level IV'),
        ('Status belum ada', ''),
      ])
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.terrain,
              color: eruptionActivityColor(entry.$2),
              size: 18,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                entry.$1,
                style: TextStyle(
                  color: context.ranah.textPrimary,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
    ],
  );
}

EruptionAssessment assessEruptionLocation({
  required String spatialStatus,
  required List<EruptionKrbFeature> features,
  required List<SiagaGuide> reports,
  required double? accuracyMeters,
  bool simulatedPoint = false,
}) {
  if (!simulatedPoint && (accuracyMeters == null || accuracyMeters > 1000)) {
    return const EruptionAssessment(
      kind: EruptionAssessmentKind.unknown,
      title: 'Posisi perlu diperiksa lagi',
      reason:
          'Lokasi perangkat belum cukup tepat. Tekan Perbarui Lokasi untuk mencoba lagi.',
    );
  }
  final subject = simulatedPoint ? 'Titik simulasi' : 'Lokasi Anda';
  if (spatialStatus == 'no_data') {
    return EruptionAssessment(
      kind: EruptionAssessmentKind.noIntersection,
      title: '$subject berada di luar zona bahaya gunung pada peta ini',
      reason:
          'Dampak erupsi bisa mencapai luar zona. Tetap ikuti arahan petugas.',
    );
  }
  if (spatialStatus != 'hasil_tersedia' || features.isEmpty) {
    return EruptionAssessment(
      kind: EruptionAssessmentKind.unknown,
      title: 'Paparan erupsi belum dapat ditentukan',
      reason:
          'Belum ada informasi yang cukup untuk menilai titik ini. Ikuti arahan petugas setempat.',
    );
  }
  final byName = {
    for (final report in reports) normalizeVolcanoName(report.name): report,
  };
  final matches = <(EruptionKrbFeature, SiagaGuide, int)>[];
  for (final feature in features) {
    final report = byName[normalizeVolcanoName(feature.volcanoName)];
    final level = eruptionActivityLevel(report?.status);
    if (report == null || level == null) {
      return EruptionAssessment(
        kind: EruptionAssessmentKind.unknown,
        title: '$subject berada di zona bahaya pada peta',
        reason:
            'Status gunung belum dapat dipastikan. Periksa pengumuman terbaru dari petugas.',
      );
    }
    if (report.retrievedAt != null &&
        DateTime.now().difference(report.retrievedAt!).inDays > 7) {
      return EruptionAssessment(
        kind: EruptionAssessmentKind.unknown,
        title: '$subject berada di zona bahaya pada peta',
        reason:
            'Laporan terakhir sudah lebih dari tujuh hari. Tanyakan kondisi terbaru kepada petugas.',
      );
    }
    matches.add((feature, report, level));
  }
  matches.sort((a, b) => b.$3.compareTo(a.$3));
  final selected = matches.first;
  final feature = selected.$1;
  final guide = selected.$2;
  if (selected.$3 == 1) {
    return EruptionAssessment(
      kind: EruptionAssessmentKind.normalInKrb,
      title: simulatedPoint
          ? 'Gunung berstatus normal, titik simulasi tetap di zona bahaya'
          : 'Gunung berstatus normal, lokasi Anda tetap di zona bahaya',
      reason:
          'Gunung ${guide.name} berstatus Normal. Tetap patuhi larangan di sekitar gunung.',
      guide: guide,
      zone: feature.zone,
      mapYear: feature.mapYear,
      distanceToBoundaryMeters: feature.distanceToBoundaryMeters,
      exitBearingDegrees: feature.exitBearingDegrees,
    );
  }
  return EruptionAssessment(
    kind: EruptionAssessmentKind.monitor,
    title: 'Perhatikan rekomendasi Gunung ${guide.name}',
    reason:
        '$subject berada di zona bahaya Gunung ${guide.name}. Status gunung: ${guide.status}. Ikuti arahan petugas.',
    guide: guide,
    zone: feature.zone,
    mapYear: feature.mapYear,
    distanceToBoundaryMeters: feature.distanceToBoundaryMeters,
    exitBearingDegrees: feature.exitBearingDegrees,
  );
}

/// Compass label for the shortest direction out of the mapped hazard polygon.
String exitCompassLabel(double degrees) {
  const points = [
    'utara',
    'timur laut',
    'timur',
    'tenggara',
    'selatan',
    'barat daya',
    'barat',
    'barat laut',
  ];
  return points[(((degrees % 360) + 360) % 360 / 45).round() % 8];
}

/// One-line exit hint, or null when the polygon boundary is unknown.
String? exitHintText(int? distanceMeters, double? bearingDegrees) {
  if (distanceMeters == null ||
      distanceMeters < 0 ||
      bearingDegrees == null ||
      !bearingDegrees.isFinite)
    return null;
  final distance = distanceMeters >= 1000
      ? '${(distanceMeters / 1000).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ',')} km'
      : '$distanceMeters m';
  return 'Batas zona terdekat ±$distance ke arah '
      '${exitCompassLabel(bearingDegrees)}. Ini arah keluar darurat dari '
      'poligon peta, bukan jalur evakuasi resmi.';
}
