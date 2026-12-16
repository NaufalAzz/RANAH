import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:flutter/material.dart';

import '../pages/gunung_report_page.dart';
import '../services/gunung_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_page_banner.dart';
import '../widgets/gunung_freshness_notice.dart';
import '../widgets/ranah_page_route.dart';

const _activityLevels =
    <({String label, String key, Color color, IconData icon})>[
      (
        label: 'Level IV - Awas',
        key: 'iv',
        color: AppColors.danger,
        icon: Icons.warning_rounded,
      ),
      (
        label: 'Level III - Siaga',
        key: 'iii',
        color: AppColors.watch,
        icon: Icons.warning_amber_rounded,
      ),
      (
        label: 'Level II - Waspada',
        key: 'ii',
        color: AppColors.warning,
        icon: Icons.change_circle_outlined,
      ),
      (
        label: 'Level I - Normal',
        key: 'i',
        color: AppColors.normal,
        icon: Icons.check_circle_outline_rounded,
      ),
    ];

class VolcanicActivityPage extends StatefulWidget {
  const VolcanicActivityPage({
    super.key,
    required this.onBack,
    this.onOpenMap,
    this.repository,
  });

  final VoidCallback onBack;
  final VoidCallback? onOpenMap;
  final GunungDataRepository? repository;

  @override
  State<VolcanicActivityPage> createState() => _VolcanicActivityPageState();
}

class _VolcanicActivityPageState extends State<VolcanicActivityPage> {
  late final GunungDataRepository _repository;
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _items = [];
  DateTime? _lastCheckedAt;
  Object? _syncError;
  bool _isLoading = true;
  bool _isFromCache = true;
  bool _apiReturnedEmpty = false;
  bool _syncing = false;
  String _query = '';
  String? _selectedLevel;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? GunungRepository();
    _initialize();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final cached = await _repository.readGunungCache();
      if (!mounted) return;
      setState(() {
        _items = cached.items;
        _lastCheckedAt = cached.lastCheckedAt;
        _isFromCache = true;
        _isLoading = _items.isEmpty && _lastCheckedAt == null;
      });
    } catch (_) {
      // Network sync below is still useful if the local database cannot open.
    }
    await _reload();
  }

  Future<void> _reload() async {
    if (_syncing) return;
    setState(() {
      _syncing = true;
      _syncError = null;
      if (_items.isEmpty && _lastCheckedAt == null) _isLoading = true;
    });
    try {
      final snapshot = await _repository.syncGunung();
      if (!mounted) return;
      setState(() {
        _items = snapshot.items;
        _lastCheckedAt = snapshot.lastCheckedAt;
        _isFromCache = false;
        _apiReturnedEmpty = snapshot.apiReturnedEmpty;
        _syncError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _syncError = Object());
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _syncing = false;
        });
      }
    }
  }

  String _status(dynamic value) {
    final status = value?.toString().trim() ?? '';
    return status.isEmpty ? 'Belum diverifikasi' : status;
  }

  String? _levelKey(dynamic value) {
    final status = _status(value).toLowerCase();
    final match = RegExp(r'\blevel\s*(iv|iii|ii|i|4|3|2|1)\b')
        .firstMatch(status);
    if (match == null) return null;
    return switch (match.group(1)) {
      '4' => 'iv',
      '3' => 'iii',
      '2' => 'ii',
      '1' => 'i',
      final key => key,
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Scaffold(
      backgroundColor: tokens.pageBg,
      body: Column(
        children: [
          AppPageBanner(
            icon: Icons.landscape_outlined,
            eyebrow: 'Pemantauan PVMBG',
            title: 'Aktivitas Gunung Api',
            subtitle: 'Pantau status level gunung api dan laporan resmi',
            accent: tokens.accentWarm,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
            ),
            actions: [
              IconButton(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back_rounded, size: 20),
                constraints: const BoxConstraints.tightFor(
                  width: 44,
                  height: 44,
                ),
                padding: EdgeInsets.zero,
                tooltip: 'Kembali',
              ),
              IconButton(
                onPressed: _reload,
                icon: const Icon(Icons.refresh_rounded, size: 20),
                constraints: const BoxConstraints.tightFor(
                  width: 44,
                  height: 44,
                ),
                padding: EdgeInsets.zero,
                tooltip: 'Muat ulang data',
              ),
            ],
          ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(decoration: AppBackground.of(context)),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth
                        .clamp(0.0, 920.0)
                        .toDouble();
                    final inset = width >= 680 ? 24.0 : 16.0;
                    return Center(
                      child: SizedBox(
                        width: width,
                        child: _buildActivityList(inset, tablet: width >= 520),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityList(double inset, {required bool tablet}) {
    final session = RanahSimulationScope.maybeOf(context);
    final all = [for (final item in _items) session?.project(item) ?? item];
    final groups = <String?, List<Map<String, dynamic>>>{};
    final counts = <String?, int>{};
    DateTime? retrievedAt;
    for (final item in all) {
      final level = _levelKey(item['status_aktivitas']);
      counts.update(level, (count) => count + 1, ifAbsent: () => 1);
      if ((_selectedLevel == null || level == _selectedLevel) &&
          _matchesSearch(item)) {
        (groups[level] ??= []).add(item);
      }
      final time = DateTime.tryParse(
        item['waktu_pengambilan']?.toString() ?? '',
      );
      if (time != null && (retrievedAt == null || time.isAfter(retrievedAt))) {
        retrievedAt = time;
      }
    }
    final unverified = groups[null];
    final tokens = context.ranah;
    final metadataStyle = TextStyle(
      color: tokens.textPrimary,
      fontSize: 14,
      height: 1.4,
    );
    final sources =
        all
            .map((item) => item['sumber_data']?.toString().trim() ?? '')
            .where((source) => source.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final onOpenMap = widget.onOpenMap;
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(inset, 8, inset, 24),
        children: [
          if (all.isNotEmpty) ...[
            _BentoOverview(total: all.length, counts: counts, tablet: tablet),
            const SizedBox(height: 12),
          ],
          if (onOpenMap != null) ...[
            _MapLinkTile(onOpenMap: onOpenMap),
            const SizedBox(height: 12),
          ],
          if (!_isLoading && (all.isNotEmpty || _syncError == null)) ...[
            GunungFreshnessNotice(
              isFromCache: _isFromCache,
              lastCheckedAt: _lastCheckedAt,
              sourceRetrievedAt: retrievedAt?.toIso8601String(),
              hasError: _syncError != null,
              apiReturnedEmpty: _apiReturnedEmpty && all.isNotEmpty,
            ),
            const SizedBox(height: 8),
            Text(
              sources.isEmpty
                  ? 'Sumber: belum tersedia'
                  : 'Sumber: ${sources.join(', ')}',
              style: metadataStyle,
            ),
            if (retrievedAt != null)
              Text(
                'Pengambilan data paling akhir, bukan waktu publikasi laporan.',
                style: metadataStyle,
              ),
            const SizedBox(height: 12),
          ],
          _SearchField(
            controller: _searchController,
            query: _query,
            onChanged: (value) => setState(() => _query = value),
            onClear: () {
              _searchController.clear();
              setState(() => _query = '');
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final (key, label) in <(String?, String)>[
                (null, 'Semua'),
                for (final level in _activityLevels)
                  (level.key, level.label.replaceFirst(' - ', ' ')),
              ])
                Builder(
                  builder: (context) {
                    final (bg, fg, border) = key == null
                        ? (tokens.accentSoft, tokens.accent, tokens.lineStrong)
                        : _activityLevelColors(tokens, key);
                    final selected = _selectedLevel == key;
                    return ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      onSelected: (_) => setState(() => _selectedLevel = key),
                      backgroundColor: tokens.surface,
                      selectedColor: bg,
                      checkmarkColor: fg,
                      side: BorderSide(color: selected ? fg : border),
                      labelStyle: TextStyle(
                        color: fg,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoading)
            const Center(child: LoadingSkeleton())
          else if (all.isEmpty && _syncError != null)
            _ActivityMessage(
              icon: Icons.cloud_off_outlined,
              message: 'Data gunung belum tersedia di perangkat saat offline.',
              action: FilledButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba lagi'),
              ),
            )
          else if (all.isEmpty)
            const _ActivityMessage(
              icon: Icons.landscape_outlined,
              message: 'Belum ada data gunung dari server.',
            )
          else if (groups.isEmpty)
            const _ActivityMessage(
              icon: Icons.search_off_rounded,
              message: 'Tidak ada gunung yang cocok. Coba ubah pencarian atau pilih Semua.',
            )
          else ...[
            for (final (index, level) in _activityLevels.indexed)
              if (groups.containsKey(level.key))
                _LevelSection(
                  key: ValueKey('activity-level-${4 - index}'),
                  level: level,
                  items: groups[level.key]!,
                  onOpenReport: _openReport,
                ),
            if (unverified != null)
              _UnverifiedSection(
                key: const ValueKey('activity-level-unknown'),
                items: unverified,
                onOpenReport: _openReport,
              ),
          ],
          const SizedBox(height: 12),
          Text(
            'Daftar status berasal dari halaman MAGMA yang berhasil dibaca; '
            'cakupannya bukan seluruh gunung api Indonesia. Level I–IV '
            'menyatakan tingkat aktivitas, bukan klasifikasi gunung aktif '
            'atau tidak aktif. Ikuti arahan resmi PVMBG dan petugas daerah.',
            style: TextStyle(
              color: context.ranah.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  bool _matchesSearch(Map item) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    return [
          item['nama'],
          item['provinsi'],
          item['kabupaten'],
          item['status_aktivitas'],
        ]
        .where((value) => value != null)
        .any((value) => value.toString().toLowerCase().contains(query));
  }

  void _openReport(Map item) {
    final id = item['id'];
    if (id is! int) return;
    Navigator.of(context).push(
      RanahPageRoute<void>(
        context: context,
        builder: (_) => GunungReportPage(
          gunungId: id,
          namaGunung: item['nama']?.toString(),
        ),
      ),
    );
  }
}

(Color bg, Color fg, Color border) _activityLevelColors(
  RanahThemeTokens tokens,
  String key,
) => switch (key) {
  'iv' => (tokens.eruptionBg, tokens.eruptionText, tokens.eruptionBorder),
  'iii' => (tokens.watchBg, tokens.watchText, tokens.watchBorder),
  'ii' => (tokens.warningBg, tokens.warningText, tokens.warningBorder),
  _ => (tokens.safeBg, tokens.safeText, tokens.safeBorder),
};

class _BentoOverview extends StatelessWidget {
  const _BentoOverview({
    required this.total,
    required this.counts,
    required this.tablet,
  });

  final int total;
  final Map<String?, int> counts;
  final bool tablet;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final critical = counts.containsKey('iv')
        ? 'iv'
        : counts.containsKey('iii')
        ? 'iii'
        : null;
    final (bg, fg, _) = critical == null
        ? (tokens.surfaceRaised, tokens.textPrimary, tokens.line)
        : _activityLevelColors(tokens, critical);
    final priority = _OverviewTile(
      background: bg,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Awas dan Siaga',
            style: TextStyle(
              color: fg,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            counts[null] == total
                ? 'Belum ada tingkat aktivitas yang diketahui.'
                : 'Level IV (Awas): ${counts['iv'] ?? 0} gunung\n'
                      'Level III (Siaga): ${counts['iii'] ?? 0} gunung',
            style: TextStyle(color: fg, fontSize: 14, height: 1.4),
          ),
        ],
      ),
    );
    final distribution = _OverviewTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sebaran tingkat aktivitas',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$total gunung dalam daftar',
            style: TextStyle(color: tokens.textSecondary),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final level in _activityLevels)
                Text(
                  '${level.label.split(' - ').last}: ${counts[level.key] ?? 0}',
                  style: TextStyle(
                    color: _activityLevelColors(tokens, level.key).$2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (counts.containsKey(null))
                Text(
                  'Belum diketahui: ${counts[null]}',
                  style: TextStyle(color: tokens.textSecondary),
                ),
            ],
          ),
        ],
      ),
    );
    return tablet
        ? IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 5, child: priority),
                const SizedBox(width: 12),
                Expanded(flex: 4, child: distribution),
              ],
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [priority, const SizedBox(height: 12), distribution],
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
      radius: 14,
      padding: const EdgeInsets.all(16),
      background: background,
      child: child,
    );
  }
}

class _MapLinkTile extends StatelessWidget {
  const _MapLinkTile({required this.onOpenMap});

  final VoidCallback onOpenMap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahGlassBentoCard(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          const SizedBox(
            width: 70,
            child: EvacuationMapPreview(showLegend: false),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextButton.icon(
              onPressed: onOpenMap,
              icon: const Icon(Icons.map_outlined),
              label: const Text('Buka peta interaktif'),
              style: TextButton.styleFrom(
                alignment: Alignment.centerLeft,
                foregroundColor: tokens.accent,
                minimumSize: const Size(48, 48),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onClear,
  });
  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: TextStyle(color: tokens.textPrimary),
      decoration: InputDecoration(
        hintText: 'Cari nama gunung atau provinsi',
        hintStyle: TextStyle(color: tokens.textMuted),
        prefixIcon: Icon(Icons.search_rounded, color: tokens.textSecondary),
        suffixIcon: query.isEmpty
            ? null
            : IconButton(
                onPressed: onClear,
                icon: Icon(Icons.close_rounded, color: tokens.textSecondary),
                tooltip: 'Hapus pencarian',
              ),
        filled: true,
        fillColor: tokens.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide(color: tokens.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide(color: tokens.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide(color: tokens.accent, width: 1.5),
        ),
      ),
    );
  }
}

class _LevelSection extends StatelessWidget {
  const _LevelSection({
    super.key,
    required this.level,
    required this.items,
    required this.onOpenReport,
  });
  final ({String label, String key, Color color, IconData icon}) level;
  final List<Map> items;
  final ValueChanged<Map> onOpenReport;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final tokens = context.ranah;
    final (_, fg, _) = _activityLevelColors(tokens, level.key);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.line),
        boxShadow: tokens.elevation,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 8),
            child: Text(
              '${level.label}  •  ${items.length} gunung',
              style: TextStyle(
                color: fg,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          for (final item in items)
            _GunungRow(item: item, statusColor: fg, onOpenReport: onOpenReport),
        ],
      ),
    );
  }
}

class _UnverifiedSection extends StatelessWidget {
  const _UnverifiedSection({
    super.key,
    required this.items,
    required this.onOpenReport,
  });
  final List<Map> items;
  final ValueChanged<Map> onOpenReport;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.warningBorder),
        boxShadow: tokens.elevation,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 8),
            child: Text(
              'Belum diverifikasi  •  ${items.length} gunung',
              style: TextStyle(
                color: tokens.warningText,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          for (final item in items)
            _GunungRow(
              item: item,
              statusColor: tokens.warningText,
              onOpenReport: onOpenReport,
            ),
        ],
      ),
    );
  }
}

class _GunungRow extends StatelessWidget {
  const _GunungRow({
    required this.item,
    required this.statusColor,
    required this.onOpenReport,
  });
  final Map item;
  final Color statusColor;
  final ValueChanged<Map> onOpenReport;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final nama = item['nama']?.toString() ?? 'Nama gunung belum tersedia';
    final lokasi = [item['kabupaten'], item['provinsi']]
        .where((value) => value != null && value.toString().trim().isNotEmpty)
        .join(', ');
    final reportButton = TextButton(
      onPressed: item['id'] is int ? () => onOpenReport(item) : null,
      style: TextButton.styleFrom(
        foregroundColor: tokens.accent,
        disabledForegroundColor: tokens.textMuted,
        padding: EdgeInsets.zero,
        minimumSize: const Size(48, AppSizes.minimumTapTarget),
        visualDensity: VisualDensity.standard,
      ),
      child: const Text(
        'Lihat Laporan',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: tokens.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            height: 48,
            decoration: BoxDecoration(
              color: tokens.surfaceRaised,
              borderRadius: BorderRadius.circular(6),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: VolcanoArtwork(name: nama, showLabel: false),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nama,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  lokasi.isEmpty ? 'Lokasi belum tersedia' : lokasi,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: tokens.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 3),
                Text(
                  item['status_aktivitas']?.toString().trim().isNotEmpty == true
                      ? item['status_aktivitas'].toString()
                      : 'Belum diverifikasi',
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                reportButton,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityMessage extends StatelessWidget {
  const _ActivityMessage({
    required this.icon,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: tokens.textPrimary, size: 42),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textPrimary, fontSize: 14),
            ),
            if (action != null) ...[const SizedBox(height: 12), action!],
          ],
        ),
      ),
    );
  }
}
