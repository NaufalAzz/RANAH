import 'package:flutter/material.dart';

import 'siaga_guide.dart';
import 'eruption_assessment.dart';
import 'loading_skeleton.dart';
import 'ranah_theme_system.dart';

class SiagaMapCard extends StatelessWidget {
  const SiagaMapCard({
    required this.volcanoName,
    required this.onOpenGuide,
    this.guide,
    this.assessment,
    this.loading = false,
    this.error,
    super.key,
  });

  final String volcanoName;
  final SiagaGuide? guide;
  final EruptionAssessment? assessment;
  final bool loading;
  final String? error;
  final VoidCallback? onOpenGuide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.ranah;
    final selectedGuide = assessment == null ? guide : assessment!.guide;
    final showRecommendation = assessment?.showRecommendation ?? true;
    final points = showRecommendation
        ? selectedGuide?.recommendationParagraphs ?? const <String>[]
        : const <String>[];
    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.line),
        boxShadow: tokens.elevation,
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: tokens.accentSoft,
                  foregroundColor: tokens.accent,
                  child: const Icon(Icons.landscape_rounded),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        assessment?.title ?? 'Siaga Erupsi · $volcanoName',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
                      Text(
                        selectedGuide?.status ??
                            (assessment == null
                                ? 'Status sedang dimuat'
                                : 'Hasil pemeriksaan lokasi'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (loading) const LoadingSkeleton(),
            if (error != null)
              Text(error!, style: TextStyle(color: tokens.warningText)),
            if (assessment != null) ...[
              Text(
                assessment!.reason,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (assessment?.exitHint case final hint?) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: tokens.accentSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: tokens.line),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.exit_to_app_rounded,
                      size: 18,
                      color: tokens.warningText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        hint,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (selectedGuide != null && showRecommendation) ...[
              Text(
                'Sumber: ${selectedGuide.source} · ${selectedGuide.displayPeriod}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: tokens.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              for (final point in points.take(2))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    RegExp(r'^\d+[.)]\s').hasMatch(point) ? point : '• $point',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
              if (points.isEmpty)
                Text(
                  'Rekomendasi belum tersedia pada laporan ini.',
                  style: TextStyle(color: tokens.textSecondary),
                ),
            ],
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: loading ? null : onOpenGuide,
              style: FilledButton.styleFrom(
                backgroundColor: tokens.accent,
                foregroundColor: tokens.onAccent,
                minimumSize: const Size(48, 48),
              ),
              icon: const Icon(Icons.health_and_safety_outlined),
              label: Text(
                showRecommendation
                    ? 'Buka Panduan Siaga Lengkap'
                    : 'Lihat penjelasan',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
