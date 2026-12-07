import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../data/emergency_contacts.dart';
import '../data/home_stories.dart';
import '../models/gunung_data.dart';
import '../widgets/home_story_image.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    required this.onStoryTap,
    this.onOpenContacts,
    this.onAllNews,
    this.onMap,
    this.onGuide,
    this.onAlerts,
    this.onActivity,
    this.onOpenVoice,
    this.onEvacuation,
    this.stories = homeStories,
    this.volcanoes = const [],
    this.alertCount = 0,
    this.heroTopInset = 20,
    this.isLoading = false,
    this.error,
    this.onRetry,
    super.key,
  });

  final ValueChanged<HomeStory> onStoryTap;
  final VoidCallback? onOpenContacts;
  final VoidCallback? onAllNews;
  final VoidCallback? onMap, onGuide, onAlerts, onActivity, onOpenVoice;
  final VoidCallback? onEvacuation;
  final List<HomeStory> stories;
  final List<GunungRecord> volcanoes;
  final int alertCount;
  final double heroTopInset;
  final bool isLoading;
  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      color: tokens.pageBg,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LandscapeIntro(
              onMap: onMap,
              onGuide: onGuide,
              onAlerts: onAlerts,
              alertCount: alertCount,
              topInset: heroTopInset,
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 64),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _BentoGrid(
                        volcanoes: volcanoes,
                        alertCount: alertCount,
                        onMap: onMap,
                        onActivity: onActivity,
                        onAlerts: onAlerts,
                        onOpenContacts: onOpenContacts,
                        onOpenVoice: onOpenVoice,
                        onEvacuation: onEvacuation,
                        onGuide: onGuide,
                      ),
                      const SizedBox(height: 52),
                      _NewsPreview(
                        stories: stories,
                        isLoading: isLoading,
                        error: error,
                        onRetry: onRetry,
                        onStoryTap: onStoryTap,
                        onAllNews: onAllNews,
                      ),
                      const SizedBox(height: 36),
                      Text(
                        'Foto Bromo-Tengger: Indra Bastari · CC BY 2.0 · '
                        'Peta dan status dirujuk dari sumber resmi.',
                        style: TextStyle(color: tokens.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BentoGrid extends StatelessWidget {
  const _BentoGrid({
    required this.volcanoes,
    required this.alertCount,
    required this.onMap,
    required this.onActivity,
    required this.onAlerts,
    required this.onOpenContacts,
    required this.onOpenVoice,
    required this.onEvacuation,
    required this.onGuide,
  });

  final List<GunungRecord> volcanoes;
  final int alertCount;
  final VoidCallback? onMap, onActivity, onAlerts;
  final VoidCallback? onOpenContacts, onOpenVoice, onEvacuation, onGuide;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const gap = 16.0;
        if (width < 760 || MediaQuery.textScalerOf(context).scale(16) > 16) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MapTile(onMap: onMap, height: 300),
              const SizedBox(height: gap),
              _AlertTile(count: alertCount, onTap: onAlerts, height: 156),
              const SizedBox(height: gap),
              _ContactsTile(onOpenContacts: onOpenContacts),
              const SizedBox(height: gap),
              _VolcanoTile(volcanoes: volcanoes, onTap: onActivity),
              const SizedBox(height: gap),
              _SmallTile(
                icon: Icons.route_outlined,
                kicker: 'Jalur aman',
                title: 'Rute evakuasi',
                body:
                    'Simulasi jalur pejalan kaki menuju titik kumpul terdekat.',
                onTap: onEvacuation,
              ),
              const SizedBox(height: gap),
              _SmallTile(
                icon: Icons.mic_none_rounded,
                kicker: 'Aksesibilitas',
                title: 'Navigasi suara',
                body: 'Sebutkan fitur yang dibutuhkan tanpa menyentuh layar.',
                onTap: onOpenVoice,
              ),
            ],
          );
        }
        final mapWidth = (width - gap) * 0.6;
        final sideWidth = width - gap - mapWidth;
        final leftMapHeight = 372.0;
        final sideHeight = (leftMapHeight - gap) / 2;
        final third = (width - gap * 2) / 3;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: mapWidth,
                  child: _MapTile(onMap: onMap, height: leftMapHeight),
                ),
                const SizedBox(width: gap),
                SizedBox(
                  width: sideWidth,
                  child: Column(
                    children: [
                      _AlertTile(
                        count: alertCount,
                        onTap: onAlerts,
                        height: sideHeight,
                      ),
                      const SizedBox(height: gap),
                      _ContactsTile(
                        onOpenContacts: onOpenContacts,
                        height: sideHeight,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: gap),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: third,
                  child: _VolcanoTile(volcanoes: volcanoes, onTap: onActivity),
                ),
                const SizedBox(width: gap),
                SizedBox(
                  width: third,
                  child: _SmallTile(
                    icon: Icons.route_outlined,
                    kicker: 'Jalur aman',
                    title: 'Rute evakuasi',
                    body: 'Simulasi jalur pejalan kaki menuju titik kumpul terdekat.',
                    onTap: onEvacuation,
                  ),
                ),
                const SizedBox(width: gap),
                SizedBox(
                  width: third,
                  child: _SmallTile(
                    icon: Icons.mic_none_rounded,
                    kicker: 'Aksesibilitas',
                    title: 'Navigasi suara',
                    body:
                        'Sebutkan fitur yang dibutuhkan tanpa menyentuh layar.',
                    onTap: onOpenVoice,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.child,
    this.onTap,
    this.height,
    this.color,
    this.padding = const EdgeInsets.all(22),
  });

  final Widget child;
  final VoidCallback? onTap;
  final double? height;
  final Color? color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height ?? 0),
      child: Material(
        color: color ?? tokens.surface,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: tokens.accentSoft,
          highlightColor: tokens.accentSoft,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class _MapTile extends StatelessWidget {
  const _MapTile({required this.onMap, required this.height});

  final VoidCallback? onMap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return _Tile(
      height: height,
      onTap: onMap,
      padding: EdgeInsets.zero,
      color: tokens.isDark ? tokens.surfaceRaised : tokens.surface,
      child: Padding(
        padding: EdgeInsets.all(height < 320 ? 18 : 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.public_rounded, size: 16, color: tokens.accent),
                const SizedBox(width: 8),
                Text(
                  'PETA & EVAKUASI',
                  style: TextStyle(
                    color: tokens.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Temukan gunung terdekat\ndan jalur aman',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontFamilyFallback: const ['serif'],
                color: tokens.textPrimary,
                fontSize: height < 320 ? 24 : 32,
                height: 1.12,
                letterSpacing: -.6,
              ),
            ),
            const SizedBox(height: 16),
            if (height >= 320)
              Wrap(
                spacing: 18,
                runSpacing: 4,
                children: [
                  _MapFact(
                    icon: Icons.landscape_outlined,
                    label: 'Gunung terdekat',
                  ),
                  _MapFact(
                    icon: Icons.alt_route_rounded,
                    label: 'Simulasi rute',
                  ),
                  _MapFact(
                    icon: Icons.pin_drop_outlined,
                    label: 'Titik kumpul OSM',
                  ),
                ],
              ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onMap,
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Buka peta'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                backgroundColor: tokens.accent,
                foregroundColor: tokens.onAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapFact extends StatelessWidget {
  const _MapFact({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: tokens.textMuted),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: tokens.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({
    required this.count,
    required this.onTap,
    required this.height,
  });

  final int count;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return _Tile(
      height: height,
      onTap: onTap,
      color: tokens.eruptionBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_active_outlined,
                size: 19,
                color: tokens.eruptionText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'PERINGATAN',
                  style: TextStyle(
                    color: tokens.eruptionText,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                  ),
                ),
              ),
              if (count > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.eruption,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            count > 0
                ? '$count peringatan gempa belum dibaca'
                : 'Tidak ada peringatan baru',
            style: TextStyle(
              color: tokens.eruptionText,
              fontSize: height < 170 ? 15 : 18,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Umpan resmi BMKG dan BNPB.',
            style: TextStyle(color: tokens.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ContactsTile extends StatelessWidget {
  const _ContactsTile({required this.onOpenContacts, this.height});

  final VoidCallback? onOpenContacts;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final contacts = emergencyContacts.take(3).toList();
    return _Tile(
      height: height,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      color: tokens.isDark ? tokens.surface : tokens.surfaceSubtle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.call_outlined, size: 17, color: tokens.accentWarm),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Kontak Darurat',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .2,
                  ),
                ),
              ),
              if (onOpenContacts != null)
                TextButton(
                  onPressed: onOpenContacts,
                  style: TextButton.styleFrom(
                    foregroundColor: tokens.accent,
                    minimumSize: const Size(48, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Semua kontak'),
                ),
            ],
          ),
          const SizedBox(height: 2),
          for (final contact in contacts)
            InkWell(
              onTap: contact.numberVerified && contact.dialNumbers.isNotEmpty
                  ? () => confirmContactDial(
                      context,
                      name: contact.organization,
                      numbers: contact.dialNumbers,
                      source:
                          '${contact.sourceTitle} '
                          '(${contact.sourceOrganization}), '
                          'diakses ${contact.sourceAccessedAt}.\n'
                          '${contact.sourceUrl}',
                    )
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    SizedBox(
                      width: 104,
                      child: Text(
                        contact.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        contact.dialNumbers.join(' / '),
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 20,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.4,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _VolcanoTile extends StatelessWidget {
  const _VolcanoTile({required this.volcanoes, required this.onTap});

  final List<GunungRecord> volcanoes;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final levels = volcanoes
        .map((v) => v.activityLevel)
        .whereType<int>()
        .toList();
    final highest = levels.isEmpty
        ? null
        : levels.reduce((a, b) => a > b ? a : b);
    final label = switch (highest) {
      4 => 'Level IV · Awas',
      3 => 'Level III · Siaga',
      2 => 'Level II · Waspada',
      1 => 'Level I · Normal',
      _ => null,
    };
    return _Tile(
      onTap: onTap,
      height: 176,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.landscape_outlined, size: 17, color: tokens.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Aktivitas gunung api',
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_outward_rounded,
                size: 16,
                color: tokens.textMuted,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (volcanoes.isEmpty)
            Text(
              'Data gunung\nbelum dimuat',
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 22,
                height: 1.15,
                fontWeight: FontWeight.w700,
                letterSpacing: -.4,
              ),
            )
          else ...[
            Text(
              '${volcanoes.length}',
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 38,
                height: 1,
                fontWeight: FontWeight.w700,
                letterSpacing: -1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'gunung dipantau · $label',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SmallTile extends StatelessWidget {
  const _SmallTile({
    required this.icon,
    required this.kicker,
    required this.title,
    required this.body,
    required this.onTap,
  });

  final IconData icon;
  final String kicker;
  final String title;
  final String body;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return _Tile(
      onTap: onTap,
      height: 176,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: tokens.accentWarm),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  kicker,
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .4,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_outward_rounded,
                size: 16,
                color: tokens.textMuted,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 21,
              height: 1.15,
              fontWeight: FontWeight.w700,
              letterSpacing: -.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tokens.textSecondary,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsPreview extends StatelessWidget {
  const _NewsPreview({
    required this.stories,
    required this.isLoading,
    required this.error,
    required this.onRetry,
    required this.onStoryTap,
    required this.onAllNews,
  });

  final List<HomeStory> stories;
  final bool isLoading;
  final String? error;
  final VoidCallback? onRetry;
  final ValueChanged<HomeStory> onStoryTap;
  final VoidCallback? onAllNews;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final preview = stories.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Berita Utama',
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
              ),
            ),
            if (onAllNews != null)
              TextButton.icon(
                onPressed: onAllNews,
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: const Text('Lihat semua berita'),
                style: TextButton.styleFrom(
                  foregroundColor: tokens.accent,
                  minimumSize: const Size(48, 44),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        if (error != null)
          _NewsMessage(message: 'Berita belum dapat dimuat.', onRetry: onRetry)
        else if (isLoading)
          const LoadingSkeleton()
        else if (preview.isEmpty)
          Text(
            'Belum ada berita utama.',
            style: TextStyle(color: tokens.textSecondary, fontSize: 14),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              if (!wide) {
                return Column(
                  children: [
                    for (final (index, story) in preview.indexed) ...[
                      if (index > 0) const SizedBox(height: 14),
                      _NewsCompactCard(
                        story: story,
                        onTap: () => onStoryTap(story),
                      ),
                    ],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 7,
                    child: _NewsLeadCard(
                      story: preview.first,
                      onTap: () => onStoryTap(preview.first),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    flex: 5,
                    child: Column(
                      children: [
                        for (final story in preview.skip(1))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _NewsCompactCard(
                              story: story,
                              onTap: () => onStoryTap(story),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _NewsLeadCard extends StatefulWidget {
  const _NewsLeadCard({required this.story, required this.onTap});

  final HomeStory story;
  final VoidCallback onTap;

  @override
  State<_NewsLeadCard> createState() => _NewsLeadCardState();
}

class _NewsLeadCardState extends State<_NewsLeadCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final story = widget.story;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  scale: _hovered ? 1.02 : 1,
                  child: HomeStoryImage(
                    story: story,
                    fit: BoxFit.cover,
                    assetPath: story.heroImage ?? story.image,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              story.category.toUpperCase(),
              style: TextStyle(
                color: tokens.accentWarm,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              story.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _hovered ? tokens.accent : tokens.textPrimary,
                fontSize: 21,
                height: 1.22,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              story.summary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              story.date,
              style: TextStyle(color: tokens.textMuted, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewsCompactCard extends StatefulWidget {
  const _NewsCompactCard({required this.story, required this.onTap});

  final HomeStory story;
  final VoidCallback onTap;

  @override
  State<_NewsCompactCard> createState() => _NewsCompactCardState();
}

class _NewsCompactCardState extends State<_NewsCompactCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final story = widget.story;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                width: 132,
                height: 92,
                child: HomeStoryImage(
                  story: story,
                  fit: BoxFit.cover,
                  assetPath: story.heroImage ?? story.image,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    story.category.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.accentWarm,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    story.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _hovered ? tokens.accent : tokens.textPrimary,
                      fontSize: 15,
                      height: 1.28,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    story.date,
                    style: TextStyle(color: tokens.textMuted, fontSize: 11),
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

class _NewsMessage extends StatelessWidget {
  const _NewsMessage({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Row(
      children: [
        Icon(Icons.cloud_off_outlined, size: 18, color: tokens.textMuted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: TextStyle(color: tokens.textSecondary, fontSize: 13),
          ),
        ),
        if (onRetry != null)
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(foregroundColor: tokens.accent),
            child: const Text('Coba lagi'),
          ),
      ],
    );
  }
}
