import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../data/sample_emergency_contacts.dart';
import '../models/news_item.dart';
import '../theme/app_theme.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    required this.onOpenNews,
    this.onOpenContacts,
    this.onAllNews,
    this.onMap,
    this.onGuide,
    this.onAlerts,
    this.onActivity,
    this.items = const [],
    this.isUsingFallback = false,
    this.isFromCache = false,
    this.loadError,
    this.isLoading = false,
    this.onRetry,
    super.key,
  });

  final VoidCallback? onMap, onGuide, onAlerts, onActivity;
  final VoidCallback? onAllNews;
  final VoidCallback? onOpenContacts;

  final ValueChanged<NewsItem> onOpenNews;
  final List<NewsItem> items;
  final bool isUsingFallback;
  final bool isFromCache;
  final Object? loadError;
  final bool isLoading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Material(
    color: context.ranah.pageBg,
    child: ListView(
      padding: EdgeInsets.zero,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LandscapeIntro(onMap: onMap, onGuide: onGuide, onAlerts: onAlerts),
            ValueListenableBuilder<bool>(
              valueListenable: padangContactRegion,
              builder: (context, _, _) =>
                  _EmergencyDock(onOpenAll: onOpenContacts),
            ),
            ListTile(
              leading: const Icon(Icons.landscape_outlined),
              title: const Text('Aktivitas gunung api'),
              trailing: const Icon(Icons.arrow_forward),
              onTap: onActivity,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text(
                'Berita Terbaru',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (isFromCache)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text('Berita tersimpan'),
              ),
            if (items.isEmpty)
              _NoPublishedNews(
                loadError: loadError,
                isLoading: isLoading,
                onRetry: onRetry,
              ),
            for (final (i, item) in items.take(3).indexed)
              _NewsRow(index: i + 1, item: item, onTap: onOpenNews),
            TextButton(
              onPressed: onAllNews,
              child: const Text('Lihat semua berita'),
            ),
            const Padding(padding: EdgeInsets.all(16), child: _SafetyNote()),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: const Text(
                'Foto Bromo–Tengger: Indra Bastari · CC BY 2.0',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _NoPublishedNews extends StatelessWidget {
  const _NoPublishedNews({
    this.loadError,
    this.isLoading = false,
    this.onRetry,
  });

  final Object? loadError;
  final bool isLoading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        border: Border.all(color: tokens.line),
        color: tokens.surface,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isLoading
                ? 'Memuat berita dari server...'
                : loadError == null
                ? 'Belum ada berita yang dipublikasikan.'
                : 'Berita belum dapat dimuat dari server. Periksa koneksi lalu coba lagi.',
            style: TextStyle(
              color: tokens.textSecondary,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LoadingSkeleton(),
            )
          else if (loadError != null && onRetry != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Coba lagi'),
                style: TextButton.styleFrom(foregroundColor: tokens.accent),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmergencyDock extends StatelessWidget {
  const _EmergencyDock({required this.onOpenAll});

  final VoidCallback? onOpenAll;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final contacts = sampleEmergencyContacts.take(3).toList();
    const labels = ['BNPB', 'SAR', 'Ambulans'];
    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(bottom: BorderSide(color: tokens.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 0),
            child: Row(
              children: [
                Container(width: 7, height: 7, color: tokens.eruption),
                const SizedBox(width: 8),
                Text(
                  'Kontak Darurat',
                  style: TextStyle(
                    color: tokens.eruptionText,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                const Spacer(),
                if (onOpenAll != null)
                  TextButton(
                    onPressed: onOpenAll,
                    style: TextButton.styleFrom(
                      foregroundColor: tokens.eruptionText,
                      minimumSize: const Size(0, AppSizes.minimumTapTarget),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Semua kontak'),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              children: [
                for (var i = 0; i < contacts.length; i++)
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          left: i == 0
                              ? BorderSide.none
                              : BorderSide(color: tokens.eruptionBorder),
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          key: ValueKey(
                            'home-emergency-${contacts[i].organization}',
                          ),
                          onTap:
                              contacts[i].numberVerified &&
                                  contacts[i].dialNumbers.isNotEmpty
                              ? () => confirmContactDial(
                                  context,
                                  name: contacts[i].organization,
                                  numbers: contacts[i].dialNumbers,
                                  source:
                                      '${contacts[i].sourceTitle} '
                                      '(${contacts[i].sourceOrganization}), '
                                      'diakses ${contacts[i].sourceAccessedAt}.\n'
                                      '${contacts[i].sourceUrl}',
                                )
                              : null,
                          splashColor: tokens.eruptionBorder,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 6, 8, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    contacts[i].dialNumbers.join(' / '),
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: tokens.eruptionText,
                                      fontSize: 23,
                                      height: 1.1,
                                      letterSpacing: -0.6,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  labels[i % labels.length],
                                  style: TextStyle(
                                    color: tokens.textSecondary,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
            child: Text(
              'Ketersediaan layanan bergantung wilayah dan jaringan telepon.',
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 10.5,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsRow extends StatelessWidget {
  const _NewsRow({
    required this.index,
    required this.item,
    required this.onTap,
  });

  final int index;
  final NewsItem item;
  final ValueChanged<NewsItem> onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onTap(item),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: tokens.line)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 26,
                child: Text(
                  index.toString().padLeft(2, '0'),
                  style: TextStyle(
                    color: tokens.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.category,
                      style: TextStyle(
                        color: tokens.accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 14.5,
                        height: 1.32,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.timeLabel ?? 'Tanggal kejadian belum tersedia',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: tokens.textMuted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                Icons.arrow_outward_rounded,
                size: 16,
                color: tokens.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SafetyNote extends StatelessWidget {
  const _SafetyNote();

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: tokens.line)),
      ),
      child: Text(
        'RANAH membantu menyajikan informasi. Ikuti arahan resmi petugas kebencanaan.',
        style: TextStyle(color: tokens.textMuted, fontSize: 11.5, height: 1.5),
      ),
    );
  }
}
