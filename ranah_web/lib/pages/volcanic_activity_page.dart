import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:flutter/material.dart';

import '../data/volcanic_activity_data.dart';
import '../models/gunung_data.dart';
import '../theme/ranah_theme.dart';
import '../widgets/ranah_full_width_title_background.dart';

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
      final contentWidth = width > RanahLayout.maxContentWidth
          ? RanahLayout.maxContentWidth
          : width;
      final query = _query.trim().toLowerCase();
      final visible = widget.gunung.where((item) {
        if (_selectedLevel != null && item.activityLevel != _selectedLevel) {
          return false;
        }
        return item.nama.toLowerCase().contains(query) ||
            (item.provinsi ?? '').toLowerCase().contains(query) ||
            (item.kabupaten ?? '').toLowerCase().contains(query);
      }).toList();
      final sources =
          widget.gunung
              .map((item) => item.sumberData?.trim())
              .whereType<String>()
              .where((value) => value.isNotEmpty)
              .toSet()
              .toList()
            ..sort();
      DateTime? retrievedAt;
      final levelCounts = <int, int>{};
      for (final item in widget.gunung) {
        final time = item.waktuPengambilan;
        if (time != null &&
            (retrievedAt == null || time.isAfter(retrievedAt))) {
          retrievedAt = time;
        }
        levelCounts.update(
          item.activityLevel ?? 0,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }

      final tokens = context.ranah;
      return RanahPageScrollLayout(
        maxContentWidth: contentWidth,
        horizontalInset: compact ? 16 : 28,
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
            Wrap(
              spacing: RanahSpacing.md,
              runSpacing: 6,
              children: [
                _MetaLine(
                  icon: Icons.cloud_sync_outlined,
                  text: sources.isEmpty
                      ? 'Sumber: belum tersedia'
                      : 'Sumber: ${sources.join(', ')}',
                ),
                if (retrievedAt != null)
                  _MetaLine(
                    icon: Icons.schedule_rounded,
                    text:
                        'Terakhir diambil server: '
                        '${_formatDateTime(retrievedAt)} '
                        '(bukan waktu publikasi laporan)',
                  ),
              ],
            ),
            const SizedBox(height: RanahSpacing.lg),
            _BentoOverview(
              width: contentWidth - (compact ? 32 : 56),
              total: widget.gunung.length,
              counts: levelCounts,
              onOpenMap: widget.onOpenMap,
            ),
            const SizedBox(height: RanahSpacing.lg),
            _SearchField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: RanahSpacing.sm),
            _SeverityChips(
              selectedLevel: _selectedLevel,
              onSelected: (level) => setState(() => _selectedLevel = level),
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
              else ...[
                _SectionLabel(
                  title: 'Daftar per tingkat aktivitas',
                  note: query.isEmpty && _selectedLevel == null
                      ? '${visible.length} gunung dalam daftar'
                      : '${visible.length} gunung cocok',
                ),
                const SizedBox(height: RanahSpacing.md),
                _ActivityLevelBoard(
                  gunung: visible,
                  onViewReport: widget.onViewReport,
                ),
              ],
            ],
          ],
        ),
      );
    },
  );
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: tokens.textPrimary),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 14,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _BentoOverview extends StatelessWidget {
  const _BentoOverview({
    required this.width,
    required this.total,
    required this.counts,
    required this.onOpenMap,
  });

  final double width;
  final int total;
  final Map<int, int> counts;
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final primary = _PriorityTile(counts: counts);
    final distribution = _LevelDistributionTile(total: total, counts: counts);
    final map = onOpenMap == null
        ? null
        : _MapLinkTile(onOpenMap: onOpenMap!, showPreview: width >= 400);
    if (width >= 1040) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 3, child: primary),
            const SizedBox(width: RanahSpacing.md),
            Expanded(flex: 4, child: distribution),
            if (map != null) ...[
              const SizedBox(width: RanahSpacing.md),
              Expanded(flex: 5, child: map),
            ],
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (width >= 660)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: primary),
                const SizedBox(width: RanahSpacing.md),
                Expanded(flex: 4, child: distribution),
              ],
            ),
          )
        else ...[
          primary,
          const SizedBox(height: RanahSpacing.md),
          distribution,
        ],
        if (map != null) ...[const SizedBox(height: RanahSpacing.md), map],
      ],
    );
  }
}

class _OverviewTile extends StatelessWidget {
  const _OverviewTile({required this.child, this.background});

  final Widget child;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return RanahGlassBentoCard(
      radius: RanahRadii.md,
      padding: const EdgeInsets.all(16),
      background: background,
      child: child,
    );
  }
}

class _PriorityTile extends StatelessWidget {
  const _PriorityTile({required this.counts});

  final Map<int, int> counts;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final critical = (counts[4] ?? 0) > 0
        ? 4
        : (counts[3] ?? 0) > 0
        ? 3
        : 0;
    final (fg, bg, _) = _levelColors(tokens, critical);
    final hasKnownLevel = activityLevels.any(
      (level) => counts.containsKey(level.level),
    );
    return _OverviewTile(
      background: bg,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            critical > 0 ? Icons.warning_amber_rounded : Icons.info_outline,
            color: fg,
          ),
          const SizedBox(height: 8),
          Text(
            'Awas dan Siaga',
            style: TextStyle(
              color: fg,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hasKnownLevel
                ? 'Level IV (Awas): ${counts[4] ?? 0} gunung\n'
                      'Level III (Siaga): ${counts[3] ?? 0} gunung'
                : 'Belum ada tingkat aktivitas yang diketahui.',
            style: TextStyle(color: fg, fontSize: 14, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _LevelDistributionTile extends StatelessWidget {
  const _LevelDistributionTile({required this.total, required this.counts});

  final int total;
  final Map<int, int> counts;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final unknown = counts[0] ?? 0;
    return _OverviewTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sebaran tingkat aktivitas',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            total == 0
                ? 'Belum ada data gunung.'
                : '$total gunung dalam daftar',
            style: TextStyle(color: tokens.textSecondary),
          ),
          if (total > 0) ...[
            const SizedBox(height: 8),
            for (final level in [
              ...activityLevels,
              if (unknown > 0) unknownActivityLevel,
            ])
              Padding(
                padding: const EdgeInsets.only(top: RanahSpacing.xs),
                child: Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 8,
                      color: _levelColors(tokens, level.level).$1,
                    ),
                    const SizedBox(width: RanahSpacing.sm),
                    Expanded(
                      child: Text(
                        level.name,
                        style: TextStyle(color: tokens.textPrimary),
                      ),
                    ),
                    const SizedBox(width: RanahSpacing.sm),
                    Text(
                      '${counts[level.level] ?? 0}',
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _MapLinkTile extends StatelessWidget {
  const _MapLinkTile({required this.onOpenMap, required this.showPreview});

  final VoidCallback onOpenMap;
  final bool showPreview;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return _OverviewTile(
      child: Row(
        children: [
          if (showPreview) ...[
            const Flexible(
              flex: 2,
              child: ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(RanahRadii.xs)),
                child: EvacuationMapPreview(),
              ),
            ),
            const SizedBox(width: RanahSpacing.md),
          ],
          Expanded(
            flex: 3,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Peta interaktif',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: RanahSpacing.xs),
                Text(
                  'Lihat lokasi gunung dan kawasan rawan bencana pada peta.',
                  style: TextStyle(color: tokens.textSecondary, height: 1.4),
                ),
                const SizedBox(height: RanahSpacing.xs),
                TextButton.icon(
                  onPressed: onOpenMap,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  iconAlignment: IconAlignment.end,
                  label: const Text('Buka peta interaktif'),
                  style: TextButton.styleFrom(
                    foregroundColor: tokens.accent,
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.only(right: RanahSpacing.sm),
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, required this.note});

  final String title;
  final String note;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          title,
          style: TextStyle(
            color: tokens.textPrimary,
            fontSize: 20,
            height: 1.25,
            fontWeight: FontWeight.w700,
            letterSpacing: -.2,
          ),
        ),
        Text(note, style: TextStyle(color: tokens.textMuted, fontSize: 13)),
      ],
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

class _SeverityChips extends StatelessWidget {
  const _SeverityChips({required this.selectedLevel, required this.onSelected});

  final int? selectedLevel;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      type: MaterialType.transparency,
      child: Wrap(
        spacing: RanahSpacing.sm,
        children: [
          for (final (level, label) in <(int?, String)>[
            (null, 'Semua'),
            for (final level in activityLevels)
              (
                level.level,
                'Level ${const ['I', 'II', 'III', 'IV'][level.level - 1]} ${level.name}',
              ),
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
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: TextStyle(color: tokens.textPrimary, fontSize: 16),
        decoration: InputDecoration(
          filled: true,
          fillColor: tokens.surface,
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

class _ActivityLevelBoard extends StatelessWidget {
  const _ActivityLevelBoard({required this.gunung, required this.onViewReport});

  final List<GunungRecord> gunung;
  final ValueChanged<GunungRecord> onViewReport;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final levels = <int, List<GunungRecord>>{};
      for (final item in gunung) {
        (levels[item.activityLevel ?? 0] ??= []).add(item);
      }
      final tileWidth = constraints.maxWidth >= 940
          ? (constraints.maxWidth - RanahSpacing.lg) / 2
          : constraints.maxWidth;
      return Wrap(
        spacing: RanahSpacing.lg,
        runSpacing: RanahSpacing.lg,
        children: [
          for (final level in [...activityLevels, unknownActivityLevel])
            if (levels.containsKey(level.level))
              SizedBox(
                key: ValueKey(
                  'activity-level-${level.level == 0 ? 'unknown' : level.level}',
                ),
                width: levels.length == 1 ? constraints.maxWidth : tileWidth,
                child: _ActivityLevelGroup(
                  level: level,
                  gunung: levels[level.level]!,
                  onViewReport: onViewReport,
                ),
              ),
        ],
      );
    },
  );
}

class _ActivityLevelGroup extends StatefulWidget {
  const _ActivityLevelGroup({
    required this.level,
    required this.gunung,
    required this.onViewReport,
  });

  final ActivityLevelPresentation level;
  final List<GunungRecord> gunung;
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
    final tokens = context.ranah;
    final (fg, bg, border) = _levelColors(tokens, level.level);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        boxShadow: tokens.elevation,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(width: 4, height: 22, color: border),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  level.level == 0
                      ? 'Status aktivitas belum diketahui'
                      : 'Level ${level.level} · ${level.name}',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 17,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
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
                  borderRadius: BorderRadius.circular(RanahRadii.xs),
                  border: Border.all(color: border),
                ),
                child: Text(
                  '${gunung.length} gunung',
                  style: TextStyle(
                    color: fg,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (level.level == 0) ...[
            const SizedBox(height: RanahSpacing.xs),
            Text(
              'Tingkat aktivitas belum tercantum atau tidak dapat dikenali.',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: tokens.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: RanahSpacing.md),
          for (final item in visibleGunung)
            Padding(
              padding: const EdgeInsets.only(bottom: RanahSpacing.sm),
              child: _ActivityVolcanoRow(
                gunung: item,
                level: level,
                onViewReport: () => widget.onViewReport(item),
              ),
            ),
          if (hasMore)
            Padding(
              padding: const EdgeInsets.only(top: RanahSpacing.xs),
              child: Align(
                alignment: Alignment.centerLeft,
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
                      borderRadius: BorderRadius.circular(RanahRadii.md),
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
    final reportButton = TextButton.icon(
      onPressed: onViewReport,
      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
      iconAlignment: IconAlignment.end,
      label: const Text('Lihat Laporan'),
      style: TextButton.styleFrom(
        foregroundColor: tokens.accent,
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: RanahSpacing.sm),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: tokens.surfaceSubtle,
        borderRadius: BorderRadius.circular(RanahRadii.md),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final inline = constraints.maxWidth >= 420;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(RanahRadii.xs),
                child: Container(
                  width: 44,
                  height: 44,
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
                        fontSize: 15.5,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        color: tokens.textPrimary,
                      ),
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
                    const SizedBox(height: 3),
                    Text(
                      _activityStatus(gunung.statusAktivitas),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Sumber: ${_sourceName(gunung.sumberData)} · '
                      'Diambil server: ${_formatDateTime(gunung.waktuPengambilan)}',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: tokens.textPrimary,
                      ),
                    ),
                    if (!inline) reportButton,
                  ],
                ),
              ),
              if (inline) ...[
                const SizedBox(width: RanahSpacing.sm),
                reportButton,
              ],
            ],
          );
        },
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
