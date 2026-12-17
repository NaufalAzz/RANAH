import 'dart:math' as math;

import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:flutter/material.dart';

import '../data/volcanic_activity_data.dart';
import '../models/gunung_data.dart';
import '../theme/ranah_theme.dart';
import '../widgets/ranah_full_width_title_background.dart';

const _maxContentWidth = 1360.0;
const _romans = ['I', 'II', 'III', 'IV'];

class VolcanicActivityPage extends StatefulWidget {
  const VolcanicActivityPage({
    required this.onBack,
    required this.onViewReport,
    required this.gunung,
    required this.isLoading,
    required this.error,
    required this.onRetry,
    this.onOpenMap,
    super.key,
  });

  final VoidCallback onBack;
  final ValueChanged<GunungRecord> onViewReport;
  final List<GunungRecord> gunung;
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;
  final VoidCallback? onOpenMap;

  @override
  State<VolcanicActivityPage> createState() => _VolcanicActivityPageState();
}

class _VolcanicActivityPageState extends State<VolcanicActivityPage> {
  final _searchController = TextEditingController();
  String _query = '';
  int? _selectedLevel;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final compact = width < 760;
      final contentWidth = math.min(width, _maxContentWidth);
      final query = _query.trim().toLowerCase();
      final filtering = query.isNotEmpty || _selectedLevel != null;
      final counts = <int, int>{};
      DateTime? retrievedAt;
      for (final item in widget.gunung) {
        counts.update(
          item.activityLevel ?? 0,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        final time = item.waktuPengambilan;
        if (time != null &&
            (retrievedAt == null || time.isAfter(retrievedAt))) {
          retrievedAt = time;
        }
      }
      final visible = widget.gunung.where((item) {
        if (_selectedLevel != null && item.activityLevel != _selectedLevel) {
          return false;
        }
        return query.isEmpty ||
            item.nama.toLowerCase().contains(query) ||
            (item.provinsi ?? '').toLowerCase().contains(query) ||
            (item.kabupaten ?? '').toLowerCase().contains(query);
      }).toList();
      final groups = <int, List<GunungRecord>>{};
      for (final item in visible) {
        (groups[item.activityLevel ?? 0] ??= []).add(item);
      }
      final ordered = [
        for (final level in activityLevels)
          if (groups[level.level] != null) level,
        if (groups[0] != null) unknownActivityLevel,
      ];
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final columns = width >= 1080 && scale < 1.25
          ? 3
          : width >= 700
          ? 2
          : 1;
      final tokens = context.ranah;
      return RanahPageScrollLayout(
        maxContentWidth: contentWidth,
        horizontalInset: compact ? 20 : 32,
        title: RanahFullWidthTitleBackground(
          color: tokens.surfaceRaised,
          maxContentWidth: contentWidth,
          bottomBorder: BorderSide(color: tokens.line),
          showContours: false,
          child: RanahFeatureHeader(
            icon: Icons.landscape_outlined,
            eyebrow: 'Pemantauan PVMBG',
            title: 'Aktivitas Gunung Api',
            subtitle: 'Pantau status level gunung api dan laporan resmi',
            accent: tokens.accentWarm,
            minHeight: RanahPageHeaderStyle.minHeight,
            padding: EdgeInsets.symmetric(
              horizontal: RanahPageHeaderStyle.horizontalPadding,
              vertical: RanahPageHeaderStyle.verticalPadding,
            ),
            iconSize: RanahPageHeaderStyle.iconSize + 14,
            iconGap: RanahPageHeaderStyle.iconGap,
            eyebrowStyle: RanahPageHeaderStyle.kickerFor(context),
            titleStyle: RanahPageHeaderStyle.titleFor(context),
            subtitleStyle: RanahPageHeaderStyle.subtitleFor(context),
            background: tokens.surfaceRaised,
            borderRadius: BorderRadius.zero,
            border: Border(bottom: BorderSide(color: tokens.line)),
            actions: compact
                ? [
                    IconButton(
                      onPressed: widget.onBack,
                      icon: const Icon(Icons.arrow_back_rounded, size: 20),
                      tooltip: 'Kembali',
                    ),
                    IconButton(
                      onPressed: widget.onRetry,
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                      tooltip: 'Segarkan',
                    ),
                  ]
                : [
                    RanahHeaderAction(
                      icon: Icons.arrow_back_rounded,
                      label: 'Kembali',
                      onPressed: widget.onBack,
                    ),
                    RanahHeaderAction(
                      icon: Icons.refresh_rounded,
                      label: 'Segarkan',
                      onPressed: widget.onRetry,
                    ),
                  ],
          ),
        ),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: RanahSpacing.md),
            _CommandBar(
              controller: _searchController,
              onSearch: (value) => setState(() => _query = value),
              counts: counts,
              selectedLevel: _selectedLevel,
              onSelected: (level) => setState(() => _selectedLevel = level),
              retrievedAt: retrievedAt,
              onOpenMap: widget.onOpenMap,
            ),
            const SizedBox(height: RanahSpacing.lg),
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
            else if (widget.gunung.isEmpty)
              const _ActivityLoadState(
                message: 'Belum ada data gunung dari server.',
              )
            else ...[
              if (widget.isLoading || widget.error != null) ...[
                if (widget.isLoading)
                  const LinearProgressIndicator()
                else
                  _ActivityLoadState(
                    message: 'Pembaruan gagal. Menampilkan data yang terakhir diterima.',
                    onRetry: widget.onRetry,
                  ),
                const SizedBox(height: RanahSpacing.md),
              ],
              if (visible.isEmpty)
                const _EmptySearchResult()
              else
                for (final level in ordered) ...[
                  _ActivityTier(
                    key: ValueKey(
                      'activity-level-${level.level == 0 ? 'unknown' : level.level}',
                    ),
                    level: level,
                    gunung: groups[level.level]!,
                    onViewReport: widget.onViewReport,
                    filtering: filtering,
                    columns: columns,
                  ),
                  const SizedBox(height: 24),
                ],
            ],
          ],
        ),
      );
    },
  );
}

class _CommandBar extends StatelessWidget {
  const _CommandBar({
    required this.controller,
    required this.onSearch,
    required this.counts,
    required this.selectedLevel,
    required this.onSelected,
    required this.retrievedAt,
    required this.onOpenMap,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSearch;
  final Map<int, int> counts;
  final int? selectedLevel;
  final ValueChanged<int?> onSelected;
  final DateTime? retrievedAt;
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final total = counts.values.fold<int>(0, (sum, value) => sum + value);
    final metadata = retrievedAt == null
        ? 'Sumber: MAGMA Indonesia'
        : 'Sumber: MAGMA Indonesia · Data diambil: ${_formatDateTime(retrievedAt)}';
    return RanahGlassBentoCard(
      radius: RanahRadii.md,
      padding: const EdgeInsets.all(14),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final (level, label) in <(int?, String)>[
            (null, 'Semua · $total'),
            for (final level in activityLevels)
              if ((counts[level.level] ?? 0) > 0)
                (level.level, '${level.name} · ${counts[level.level]}'),
          ])
            Builder(
              builder: (context) {
                final (fg, bg, border) = level == null
                    ? (tokens.accent, tokens.accentSoft, tokens.accent)
                    : _levelColors(tokens, level);
                final selected = selectedLevel == level;
                return ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) => onSelected(level),
                  backgroundColor: tokens.surface,
                  selectedColor: bg,
                  checkmarkColor: fg,
                  side: BorderSide(
                    color: selected
                        ? fg
                        : level == null
                        ? tokens.lineStrong
                        : border,
                  ),
                  labelStyle: TextStyle(color: fg, fontWeight: FontWeight.w600),
                );
              },
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 240, maxWidth: 320),
            child: _SearchField(controller: controller, onChanged: onSearch),
          ),
          if (onOpenMap != null)
            TextButton.icon(
              onPressed: onOpenMap,
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Buka peta interaktif'),
              style: TextButton.styleFrom(
                foregroundColor: tokens.accent,
                minimumSize: const Size(48, 44),
              ),
            ),
          Text(
            metadata,
            style: TextStyle(color: tokens.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _ActivityTier extends StatefulWidget {
  const _ActivityTier({
    required this.level,
    required this.gunung,
    required this.onViewReport,
    required this.filtering,
    required this.columns,
    super.key,
  });

  final ActivityLevelPresentation level;
  final List<GunungRecord> gunung;
  final ValueChanged<GunungRecord> onViewReport;
  final bool filtering;
  final int columns;

  @override
  State<_ActivityTier> createState() => _ActivityTierState();
}

class _ActivityTierState extends State<_ActivityTier> {
  static const _initialVisibleCount = 6;
  bool _collapsed = false;
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final level = widget.level;
    final (fg, bg, border) = _levelColors(tokens, level.level);
    final all = widget.gunung;
    final expandable =
        (level.level == 2 || level.level == 1) &&
        all.length > _initialVisibleCount;
    final items = widget.filtering || _showAll || !expandable
        ? all
        : all.take(_initialVisibleCount).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _collapsed = !_collapsed),
          borderRadius: BorderRadius.circular(RanahRadii.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Container(width: 4, height: 20, color: border),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    level.level == 0
                        ? 'Status belum diketahui'
                        : 'Level ${_romans[level.level - 1]} · ${level.name}',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 20,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.2,
                    ),
                  ),
                ),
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
                    '${all.length} gunung',
                    style: TextStyle(
                      color: fg,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() => _collapsed = !_collapsed),
                  icon: Icon(
                    _collapsed
                        ? Icons.expand_more_rounded
                        : Icons.expand_less_rounded,
                  ),
                  tooltip: _collapsed ? 'Buka bagian' : 'Ciutkan bagian',
                ),
              ],
            ),
          ),
        ),
        if (!_collapsed) ...[
          const SizedBox(height: RanahSpacing.md),
          for (
            var index = 0;
            index < items.length;
            index += widget.columns
          ) ...[
            if (index > 0) const SizedBox(height: 14),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var column = 0; column < widget.columns; column++) ...[
                    if (column > 0) const SizedBox(width: 14),
                    Expanded(
                      child: index + column < items.length
                          ? _VolcanoCard(
                              gunung: items[index + column],
                              level: level,
                              onViewReport: widget.onViewReport,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (expandable) ...[
            const SizedBox(height: RanahSpacing.sm),
            Center(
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
                      : 'Tampilkan ${all.length - _initialVisibleCount} gunung lainnya',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: tokens.textPrimary,
                  side: BorderSide(color: tokens.lineStrong),
                  minimumSize: const Size(48, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: RanahSpacing.lg,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(RanahRadii.pill),
                  ),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _VolcanoCard extends StatelessWidget {
  const _VolcanoCard({
    required this.gunung,
    required this.level,
    required this.onViewReport,
  });

  final GunungRecord gunung;
  final ActivityLevelPresentation level;
  final ValueChanged<GunungRecord> onViewReport;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final (fg, bg, border) = _levelColors(tokens, level.level);
    final simulated = (gunung.statusAktivitas ?? '').contains('SIMULASI');
    return RanahGlassBentoCard(
      radius: RanahRadii.md,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 56,
                  height: 56,
                  color: tokens.surfaceSubtle,
                  alignment: Alignment.center,
                  child: VolcanoArtwork(name: gunung.nama, showLabel: false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          gunung.nama.trim().isEmpty
                              ? 'Nama gunung belum tersedia'
                              : gunung.nama.trim(),
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                            color: tokens.textPrimary,
                          ),
                        ),
                        if (simulated)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.eruptionBg,
                              borderRadius: BorderRadius.circular(
                                RanahRadii.xs,
                              ),
                              border: Border.all(color: tokens.eruptionBorder),
                            ),
                            child: Text(
                              'SIMULASI',
                              style: TextStyle(
                                color: tokens.eruptionText,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: .4,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _region(gunung),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.3,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: RanahSpacing.sm,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(RanahRadii.xs),
                          border: Border.all(color: border),
                        ),
                        child: Text(
                          _activityStatus(gunung.statusAktivitas),
                          style: TextStyle(
                            color: fg,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => onViewReport(gunung),
              icon: const Icon(Icons.arrow_forward_rounded, size: 16),
              iconAlignment: IconAlignment.end,
              label: const Text('Lihat Laporan'),
              style: TextButton.styleFrom(
                foregroundColor: tokens.accent,
                minimumSize: const Size(48, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: RanahSpacing.sm,
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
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
        borderRadius: BorderRadius.circular(RanahRadii.md),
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

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: TextStyle(color: tokens.textPrimary, fontSize: 15),
        decoration: InputDecoration(
          filled: true,
          fillColor: tokens.surface,
          hintText: 'Cari gunung atau provinsi...',
          hintStyle: TextStyle(color: tokens.textMuted, fontSize: 15),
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
            vertical: 10,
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

class _EmptySearchResult extends StatelessWidget {
  const _EmptySearchResult();

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        border: Border.all(color: tokens.line),
      ),
      child: Column(
        children: [
          Icon(Icons.search_off, size: 30, color: tokens.textMuted),
          const SizedBox(height: 7),
          Text(
            'Tidak ada gunung yang cocok. Coba ubah pencarian atau pilih Semua.',
            style: TextStyle(color: tokens.textPrimary),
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
