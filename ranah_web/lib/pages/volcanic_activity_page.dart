import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:flutter/material.dart';

import '../data/volcanic_activity_data.dart';
import '../models/gunung_data.dart';
import '../theme/ranah_theme.dart';
import '../widgets/ranah_full_width_title_background.dart';
import '../widgets/ranah_header.dart';

class VolcanicActivityPage extends StatefulWidget {
  const VolcanicActivityPage({
    required this.onBack,
    required this.onViewReport,
    required this.gunung,
    required this.isLoading,
    required this.error,
    required this.onRetry,
    super.key,
  });

  final VoidCallback onBack;
  final ValueChanged<GunungRecord> onViewReport;
  final List<GunungRecord> gunung;
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;

  @override
  State<VolcanicActivityPage> createState() => _VolcanicActivityPageState();
}

class _VolcanicActivityPageState extends State<VolcanicActivityPage> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final compact = width < 700;
      final contentWidth = width > RanahLayout.maxContentWidth
          ? RanahLayout.maxContentWidth
          : width;
      final horizontalInset = compact ? 8.0 : 28.0;
      final query = _query.trim().toLowerCase();
      final visible = widget.gunung.where((item) {
        return item.nama.toLowerCase().contains(query) ||
            (item.provinsi ?? '').toLowerCase().contains(query) ||
            (item.kabupaten ?? '').toLowerCase().contains(query);
      }).toList();
      final sources =
          widget.gunung
              .map((item) => item.sumberData)
              .whereType<String>()
              .toSet()
              .toList()
            ..sort();
      final retrievalTimes =
          widget.gunung
              .map((item) => item.waktuPengambilan)
              .whereType<DateTime>()
              .toList()
            ..sort((a, b) => b.compareTo(a));
      final freshness = [
        if (sources.isNotEmpty) 'Sumber API: ${sources.join(', ')}.',
        if (retrievalTimes.isNotEmpty)
          'Data diambil server: ${_formatDateTime(retrievalTimes.first)}.',
        'Waktu pengambilan bukan waktu publikasi laporan; pembaruan tidak real-time.',
      ].join(' ');

      return RanahPageScrollLayout(
        maxContentWidth: contentWidth,
        horizontalInset: horizontalInset,
        title: _ActivityTitleBanner(maxContentWidth: contentWidth),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: RanahSpacing.xl),
            _ActivityBackBar(onBack: widget.onBack),
            const SizedBox(height: RanahSpacing.lg),
            _SourceDataNotice(text: freshness),
            const SizedBox(height: RanahSpacing.sm),
            _LevelSummaryRow(
              compact: compact,
              counts: {
                for (final level in activityLevels)
                  level.level: visible
                      .where((item) => item.activityLevel == level.level)
                      .length,
              },
            ),
            const SizedBox(height: RanahSpacing.md),
            _SearchField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: RanahSpacing.md),
            if (widget.isLoading && widget.gunung.isEmpty)
              const _ActivityLoadState(
                message: 'Memuat data gunung dari server...',
                loading: true,
              )
            else if (widget.error != null && widget.gunung.isEmpty)
              _ActivityLoadState(
                message: 'Daftar gunung belum dapat dimuat.',
                onRetry: widget.onRetry,
              )
            else if (widget.isLoading)
              const LinearProgressIndicator()
            else if (widget.error != null)
              _ActivityLoadState(
                message:
                    'Pembaruan gagal. Menampilkan data yang terakhir diterima.',
                onRetry: widget.onRetry,
              )
            else if (widget.gunung.isEmpty)
              const _ActivityLoadState(
                message: 'Belum ada data gunung dari server.',
              )
            else if (visible.isEmpty)
              const _EmptySearchResult()
            else
              _ActivityGroups(
                gunung: visible,
                compact: compact,
                onViewReport: widget.onViewReport,
              ),
          ],
        ),
      );
    },
  );
}

class _ActivityTitleBanner extends StatelessWidget {
  const _ActivityTitleBanner({required this.maxContentWidth});

  final double maxContentWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahFullWidthTitleBackground(
      color: tokens.headerBg,
      maxContentWidth: maxContentWidth,
      bottomBorder: BorderSide(color: tokens.line),
      child: Container(
        constraints: const BoxConstraints(
          minHeight: RanahPageHeaderStyle.minHeight,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: RanahPageHeaderStyle.horizontalPadding,
          vertical: RanahPageHeaderStyle.verticalPadding,
        ),
        color: tokens.headerBg,
        child: Row(
          children: [
            Icon(
              Icons.landscape_outlined,
              size: RanahPageHeaderStyle.iconSize,
              color: tokens.accent,
            ),
            const SizedBox(width: RanahPageHeaderStyle.iconGap),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Siaga bencana',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RanahPageHeaderStyle.kickerFor(context),
                  ),
                  Text(
                    'Aktivitas Gunung Api',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RanahPageHeaderStyle.titleFor(context),
                  ),
                  Text(
                    'Memantau aktivitas gunung api',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RanahPageHeaderStyle.subtitleFor(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityBackBar extends StatelessWidget {
  const _ActivityBackBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: RanahSpacing.sm),
      child: Align(
        alignment: Alignment.centerLeft,
        child: RanahBackButton(onPressed: onBack),
      ),
    ),
  );
}

class _SourceDataNotice extends StatelessWidget {
  const _SourceDataNotice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border.all(color: tokens.line),
        borderRadius: BorderRadius.circular(RanahRadii.sm),
        boxShadow: tokens.elevation,
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: tokens.textSecondary, size: 18),
          const SizedBox(width: RanahSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityLoadState extends StatelessWidget {
  const _ActivityLoadState({
    required this.message,
    this.loading = false,
    this.onRetry,
  });

  final String message;
  final bool loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RanahRadii.sm),
        border: Border.all(color: tokens.line),
        boxShadow: tokens.elevation,
      ),
      child: Column(
        children: [
          if (loading) const LoadingSkeleton(),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: tokens.textPrimary),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
              style: TextButton.styleFrom(foregroundColor: tokens.accent),
            ),
          ],
        ],
      ),
    );
  }
}

class _LevelSummaryRow extends StatelessWidget {
  const _LevelSummaryRow({required this.counts, required this.compact});

  final Map<int, int> counts;
  final bool compact;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth < 350 ? 2 : 4;
      final gap = 7.0;
      final cardWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: RanahSpacing.sm,
        children: [
          for (final level in activityLevels)
            SizedBox(
              width: cardWidth,
              child: _LevelSummaryCard(
                level: level,
                count: counts[level.level] ?? 0,
                compact: compact,
              ),
            ),
        ],
      );
    },
  );
}

(Color fg, Color bg, Color border) _levelColors(
  RanahThemeTokens tokens,
  int level,
) => switch (level) {
  4 => (tokens.eruptionText, tokens.eruptionBg, tokens.eruptionBorder),
  3 => (tokens.watchText, tokens.watchBg, tokens.watchBorder),
  2 => (tokens.warningText, tokens.warningBg, tokens.warningBorder),
  1 => (tokens.safeText, tokens.safeBg, tokens.safeBorder),
  _ => (tokens.textSecondary, tokens.surfaceRaised, tokens.lineStrong),
};

class _LevelSummaryCard extends StatelessWidget {
  const _LevelSummaryCard({
    required this.level,
    required this.count,
    required this.compact,
  });

  final ActivityLevelPresentation level;
  final int count;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final (fg, bg, border) = _levelColors(tokens, level.level);
    return Container(
      constraints: BoxConstraints(minHeight: compact ? 68 : 76),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(RanahRadii.sm),
        border: Border.all(color: border.withValues(alpha: .6)),
      ),
      child: Row(
        children: [
          Icon(Icons.change_history_rounded, color: fg, size: 18),
          const SizedBox(width: RanahSpacing.sm),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: compact ? 18 : 20,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                Text(
                  'Level ${level.level} (${level.name})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.25,
                    color: fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return SizedBox(
      height: 48,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: TextStyle(color: tokens.textPrimary, fontSize: 16),
        decoration: InputDecoration(
          filled: true,
          fillColor: tokens.surfaceRaised,
          hintText: 'Cari nama gunung atau provinsi',
          hintStyle: TextStyle(color: tokens.textMuted, fontSize: 16),
          prefixIcon: Icon(Icons.search, size: 20, color: tokens.textMuted),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                  icon: Icon(Icons.close, size: 18, color: tokens.textMuted),
                  tooltip: 'Hapus pencarian',
                ),
          contentPadding: const EdgeInsets.symmetric(
            vertical: 0,
            horizontal: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(RanahRadii.pill),
            borderSide: BorderSide(color: tokens.line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(RanahRadii.pill),
            borderSide: BorderSide(color: tokens.line),
          ),
        ),
      ),
    );
  }
}

class _ActivityGroups extends StatelessWidget {
  const _ActivityGroups({
    required this.gunung,
    required this.compact,
    required this.onViewReport,
  });

  final List<GunungRecord> gunung;
  final bool compact;
  final ValueChanged<GunungRecord> onViewReport;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        border: Border.all(color: tokens.line),
        boxShadow: tokens.elevation,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: RanahSpacing.lg,
              vertical: RanahSpacing.md,
            ),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: tokens.line)),
            ),
            child: Text(
              'Daftar Tingkat Aktivitas Gunung Api',
              style: TextStyle(
                fontSize: 18,
                height: 1.25,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
          ),
        for (final level in activityLevels)
          _ActivityLevelGroup(
            key: ValueKey('activity-level-${level.level}'),
            level: level,
            gunung: gunung
                .where((item) => item.activityLevel == level.level)
                .toList(),
            compact: compact,
            onViewReport: onViewReport,
          ),
        if (gunung.any((item) => item.activityLevel == null))
          _ActivityLevelGroup(
            key: const ValueKey('activity-level-unknown'),
            level: unknownActivityLevel,
            gunung: gunung.where((item) => item.activityLevel == null).toList(),
            compact: compact,
            onViewReport: onViewReport,
          ),
        ],
      ),
    );
  }
}

class _ActivityLevelGroup extends StatefulWidget {
  const _ActivityLevelGroup({
    required this.level,
    required this.gunung,
    required this.compact,
    required this.onViewReport,
    super.key,
  });

  final ActivityLevelPresentation level;
  final List<GunungRecord> gunung;
  final bool compact;
  final ValueChanged<GunungRecord> onViewReport;

  @override
  State<_ActivityLevelGroup> createState() => _ActivityLevelGroupState();
}

class _ActivityLevelGroupState extends State<_ActivityLevelGroup> {
  static const _initialVisibleCount = 4;
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final gunung = widget.gunung;
    final level = widget.level;
    final visibleGunung = _showAll
        ? gunung
        : gunung.take(_initialVisibleCount).toList(growable: false);
    final hasMore = gunung.length > _initialVisibleCount;
    if (gunung.isEmpty && level.level != 4) return const SizedBox.shrink();
    final tokens = context.ranah;
    final (fg, bg, border) = _levelColors(tokens, level.level);
    return Container(
      padding: const EdgeInsets.fromLTRB(
        RanahSpacing.lg,
        RanahSpacing.md,
        RanahSpacing.lg,
        RanahSpacing.md,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  level.level == 0
                      ? 'Status aktivitas belum diketahui'
                      : 'Level ${level.level} · ${level.name}',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 18,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: RanahSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: RanahSpacing.sm,
                  vertical: RanahSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(RanahRadii.pill),
                  border: Border.all(color: border),
                ),
                child: Text(
                  '${gunung.length} gunung',
                  style: TextStyle(
                    color: fg,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (level.level == 0) ...[
            const SizedBox(height: RanahSpacing.xs),
            Text(
              'API tidak memberikan level aktivitas yang dapat dikenali.',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: tokens.textSecondary,
              ),
            ),
          ],
          if (gunung.isEmpty)
            Padding(
              padding: const EdgeInsets.only(
                top: RanahSpacing.md,
                bottom: RanahSpacing.xs,
              ),
              child: Text(
                'Belum ada gunung pada tingkat ini di respons API.',
                style: TextStyle(color: tokens.textSecondary),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final twoColumns =
                    !widget.compact && constraints.maxWidth >= 760;
                final rowWidth = twoColumns
                    ? (constraints.maxWidth - 12) / 2
                    : constraints.maxWidth;
                return Padding(
                  padding: const EdgeInsets.only(top: RanahSpacing.sm),
                  child: Wrap(
                    spacing: RanahSpacing.md,
                    runSpacing: RanahSpacing.md,
                    children: [
                      for (final item in visibleGunung)
                        SizedBox(
                          width: rowWidth,
                          child: _ActivityVolcanoRow(
                            gunung: item,
                            level: level,
                            onViewReport: () => widget.onViewReport(item),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          if (hasMore)
            Padding(
              padding: const EdgeInsets.only(top: RanahSpacing.md),
              child: Align(
                alignment: Alignment.center,
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _showAll = !_showAll),
                  icon: Icon(
                    _showAll
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                  ),
                  label: Text(
                    _showAll
                        ? 'Tampilkan lebih sedikit'
                        : 'Muat lainnya (${gunung.length - _initialVisibleCount})',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: tokens.textPrimary,
                    side: BorderSide(color: tokens.lineStrong),
                    minimumSize: const Size(48, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: RanahSpacing.lg,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(RanahRadii.sm),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActivityVolcanoRow extends StatelessWidget {
  const _ActivityVolcanoRow({
    required this.gunung,
    required this.level,
    required this.onViewReport,
  });

  final GunungRecord gunung;
  final ActivityLevelPresentation level;
  final VoidCallback onViewReport;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final (fg, _, _) = _levelColors(tokens, level.level);
    return Container(
      padding: const EdgeInsets.all(RanahSpacing.md),
      decoration: BoxDecoration(
        color: tokens.surfaceRaised,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        border: Border.all(color: tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(RanahRadii.sm),
                child: Container(
                  width: 48,
                  height: 48,
                  color: tokens.surface,
                  alignment: Alignment.center,
                  child: VolcanoArtwork(name: gunung.nama, showLabel: false),
                ),
              ),
              const SizedBox(width: RanahSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gunung.nama.trim().isEmpty
                          ? 'Nama gunung belum tersedia'
                          : gunung.nama.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: RanahSpacing.xs),
                    Text(
                      _region(gunung),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.25,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: RanahSpacing.xs),
                    Text(
                      _activityStatus(gunung.statusAktivitas),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                    const SizedBox(height: RanahSpacing.xs),
                    Text(
                      'Sumber: ${_sourceName(gunung.sumberData)} · '
                      'Diambil server: ${_formatDateTime(gunung.waktuPengambilan)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.25,
                        color: tokens.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: RanahSpacing.sm),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: onViewReport,
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Lihat Laporan'),
              style: OutlinedButton.styleFrom(
                foregroundColor: tokens.textPrimary,
                side: BorderSide(color: tokens.lineStrong),
                padding: const EdgeInsets.symmetric(
                  horizontal: RanahSpacing.md,
                ),
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _activityStatus(String? value) {
  final status = value?.trim();
  return status == null || status.isEmpty
      ? 'Status aktivitas belum tersedia'
      : status;
}

String _sourceName(String? value) {
  final source = value?.trim();
  return source == null || source.isEmpty ? 'Belum tersedia' : source;
}

class _EmptySearchResult extends StatelessWidget {
  const _EmptySearchResult();

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RanahRadii.sm),
        border: Border.all(color: tokens.line),
      ),
      child: Column(
        children: [
          Icon(Icons.search_off, size: 30, color: tokens.textMuted),
          const SizedBox(height: 7),
          Text(
            'Tidak ada data gunung yang cocok dengan pencarian.',
            style: TextStyle(color: tokens.textPrimary),
          ),
        ],
      ),
    );
  }
}

String _region(GunungRecord gunung) {
  final values = [gunung.kabupaten, gunung.provinsi]
      .whereType<String>()
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toList();
  return values.isEmpty
      ? 'Lokasi administratif belum tersedia'
      : values.join(', ');
}

String _formatDateTime(DateTime? value) {
  if (value == null) return 'Belum tersedia';
  final local = value.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$day/$month/${local.year} $hour:$minute';
}
