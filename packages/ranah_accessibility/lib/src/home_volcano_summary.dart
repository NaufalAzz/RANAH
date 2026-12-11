import 'package:flutter/material.dart';

import 'ranah_theme_system.dart';

/// Segmented Level I–IV distribution plus a compact count breakdown.
///
/// Counts come straight from the monitoring payload; the bar is proportional
/// and hides when there is nothing classified yet.
class HomeVolcanoSummary extends StatelessWidget {
  const HomeVolcanoSummary({
    required this.levels,
    required this.total,
    this.source,
    this.sampledAt,
    super.key,
  });

  final Iterable<int> levels;
  final int total;
  final String? source;
  final DateTime? sampledAt;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final time = sampledAt?.toLocal();
    final counts = <int, int>{};
    for (final level in levels) {
      counts.update(level, (count) => count + 1, ifAbsent: () => 1);
    }
    final unknown = total - levels.length;
    final segments = [
      (4, 'Awas', tokens.eruption),
      (3, 'Siaga', tokens.watch),
      (2, 'Waspada', tokens.warning),
      (1, 'Normal', tokens.safe),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (counts.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: Row(
                // stretch so each ColoredBox segment fills the 8px track
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (level, _, color) in segments)
                    if ((counts[level] ?? 0) > 0)
                      Expanded(
                        flex: counts[level]!,
                        child: ColoredBox(color: color),
                      ),
                  if (unknown > 0)
                    Expanded(
                      flex: unknown,
                      child: ColoredBox(color: tokens.lineStrong),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final (level, name, color) in segments)
              if ((counts[level] ?? 0) > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 7, color: color),
                    const SizedBox(width: 5),
                    Text(
                      '${counts[level]} $name',
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
            if (unknown > 0)
              Text(
                'Belum terverifikasi: $unknown',
                style: TextStyle(color: tokens.textMuted, fontSize: 11.5),
              ),
          ],
        ),
        if (source != null || time != null) ...[
          const SizedBox(height: 6),
          Text(
            [
              if (source != null) 'Sumber: $source',
              if (time != null)
                'Diperbarui ${time.day}/${time.month}/${time.year}',
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: tokens.textMuted, fontSize: 10.5),
          ),
        ],
      ],
    );
  }
}
