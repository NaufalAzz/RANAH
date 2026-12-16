import 'package:flutter/material.dart';
import 'siaga_guide.dart';
import 'ranah_theme_system.dart';
import 'volcano_reference.dart';

class EruptionKrbFeature {
  const EruptionKrbFeature({
    required this.volcanoName,
    required this.zone,
    this.hazardDescription,
    this.sourceFeatureId,
    this.mapYear,
    this.distanceToBoundaryMeters,
    this.exitBearingDegrees,
  });
  final String volcanoName;
  final String zone;
  final String? hazardDescription;
  final int? sourceFeatureId;
  final int? mapYear;
  final int? distanceToBoundaryMeters;
  final double? exitBearingDegrees;
}

enum EruptionAssessmentKind {
  monitor,
  normalInKrb,
  mappedPotential,
  noIntersection,
  unknown,
}

class EruptionAssessment {
  const EruptionAssessment({
    required this.kind,
    required this.title,
    required this.reason,
    this.sections = const {},
    this.guide,
    this.zone,
    this.mapYear,
    this.distanceToBoundaryMeters,
    this.exitBearingDegrees,
  });

  final EruptionAssessmentKind kind;
  final String title;
  final String reason;
  final Map<String, List<String>> sections;
  final SiagaGuide? guide;
  final String? zone;
  final int? mapYear;
  final int? distanceToBoundaryMeters;
  final double? exitBearingDegrees;

  /// Shown only on independent evidence: the matched report is at a raised
  /// activity level and was retrieved recently. Never derived from [kind].
  bool get showRecommendation {
    final guide = this.guide;
    if (guide == null) return false;
    final level = eruptionActivityLevel(guide.status);
    final retrievedAt = guide.retrievedAt;
    if (level == null || level < 2 || retrievedAt == null) return false;
    return DateTime.now().difference(retrievedAt).inDays <= 7;
  }

  String? get exitHint =>
      exitHintText(distanceToBoundaryMeters, exitBearingDegrees);
}

class AssessmentDetails extends StatelessWidget {
  const AssessmentDetails(this.assessment, {super.key});
  final EruptionAssessment assessment;

  @override
  Widget build(BuildContext context) {
    if (assessment.sections.isEmpty) return Text(assessment.reason);
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final section in assessment.sections.entries) ...[
              Semantics(
                header: true,
                child: Text(
                  section.key,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: context.ranah.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              for (final line in section.value)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    section.value.length > 1 ? '•  $line' : line,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.5,
                      color: context.ranah.textPrimary,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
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
  if (!simulatedPoint &&
      (accuracyMeters == null ||
          !accuracyMeters.isFinite ||
          accuracyMeters < 0 ||
          accuracyMeters > 1000)) {
    return const EruptionAssessment(
      kind: EruptionAssessmentKind.unknown,
      title: 'Posisi perlu diperiksa lagi',
      reason:
          'Lokasi perangkat belum cukup tepat. Tekan Perbarui Lokasi untuk mencoba lagi.',
    );
  }
  final subject = simulatedPoint ? 'Lokasi yang dipilih' : 'Lokasi Anda';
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
  final first = features.first;
  final maps = <String>{};
  final hazards = <String>{};
  final history = <String>{};
  final preparation = <String>[];
  for (final feature in features) {
    maps.add(
      'Peta Kawasan Rawan Bencana (BIG): ${feature.zone} Gunung ${feature.volcanoName}, ${feature.mapYear ?? 'tahun belum diketahui'}.',
    );
    final hazard = feature.hazardDescription?.trim();
    if (hazard != null && hazard.isNotEmpty)
      hazards.add(
        features.map((f) => f.volcanoName).toSet().length > 1
            ? '${feature.volcanoName}: $hazard'
            : hazard,
      );
    final report = byName[normalizeVolcanoName(feature.volcanoName)];
    if (report != null)
      history.add(
        'Riwayat ${report.name}: ${report.status}. Periode: ${report.displayPeriod}. Sumber: ${report.source}.',
      );
  }
  if (!simulatedPoint &&
      features.any(
        (f) =>
            f.distanceToBoundaryMeters != null &&
            f.distanceToBoundaryMeters! <= accuracyMeters!,
      ))
    preparation.add(
      'Posisi GPS mungkin berada di sisi lain batas. Periksa ulang atau pilih titik manual.',
    );
  preparation.add(
    'Kondisi terkini dan paparan abu belum dapat dipastikan. Kenali titik kumpul yang ditetapkan petugas. Siapkan masker dan pelindung mata.',
  );
  final sections = {
    if (hazards.isNotEmpty) 'Potensi saat erupsi': hazards.toList(),
    'Yang perlu disiapkan': preparation,
    'Rujukan peta': maps.toList(),
    if (history.isNotEmpty) 'Riwayat aktivitas': history.toList(),
  };
  return EruptionAssessment(
    kind: EruptionAssessmentKind.mappedPotential,
    title: '$subject masuk ${first.zone} Gunung ${first.volcanoName}',
    sections: sections,
    reason: sections.values.expand((lines) => lines).join('\n'),
    zone: first.zone,
    mapYear: first.mapYear,
    guide: byName[normalizeVolcanoName(first.volcanoName)],
    distanceToBoundaryMeters: first.distanceToBoundaryMeters,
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
  if (distanceMeters == null || distanceMeters < 0) return null;
  final distance = distanceMeters >= 1000
      ? '${(distanceMeters / 1000).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ',')} km'
      : '$distanceMeters m';
  return 'Jarak ke batas poligon pada peta sekitar $distance. Jalur dari lokasi ini belum terverifikasi. Ikuti rambu dan arahan petugas setempat.';
}
