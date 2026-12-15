import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart'
    show
        bnpbBulletinDays,
        newsDateMatches,
        newsEdition,
        newsRegionMatches,
        NewsEdition;

import '../models/news_item.dart';
import '../theme/app_theme.dart';
import 'api_service.dart';
import 'gunung_local_store.dart';
import 'news_api.dart';

class NewsPageResult {
  const NewsPageResult({
    required this.items,
    required this.hasMore,
    this.isFromCache = false,
    this.error,
  });

  final List<NewsItem> items;
  final bool hasMore;
  final bool isFromCache;
  final Object? error;
}

/// Berita page filter state; mirrors the shared filter semantics.
typedef NewsQuery = ({
  NewsEdition edition,
  String query,
  String category,
  String region,
  DateTimeRange? range,
});

const NewsQuery defaultNewsQuery = (
  edition: NewsEdition.latest,
  query: '',
  category: 'Semua',
  region: '',
  range: null,
);

class NewsFeedSnapshot {
  const NewsFeedSnapshot({
    required this.items,
    required this.isUsingFallback,
    required this.isFromCache,
    this.cacheWriteFailed = false,
    this.lastSyncedAt,
    this.error,
    this.hasUpdates = false,
  });

  final List<NewsItem> items;
  final bool isUsingFallback;
  final bool isFromCache;
  final bool cacheWriteFailed;
  final DateTime? lastSyncedAt;
  final Object? error;
  final bool hasUpdates;
}

class NewsRepository {
  NewsRepository({NewsApi? api, GunungLocalStore? localStore})
    : _api = api ?? ApiService(),
      _localStore = localStore ?? GunungLocalStore.instance;

  final NewsApi _api;
  final GunungLocalStore _localStore;

  bool get hasPreviewApi => _api is NewsPreviewApi;

  bool get hasPageApi => _api is NewsPageApi;

  Future<NewsPageResult> loadPage(
    NewsQuery filters, {
    int page = 1,
    int perPage = 20,
  }) async {
    final api = _api;
    if (api is! NewsPageApi) {
      final snapshot = await load();
      return NewsPageResult(
        items: _applyQuery(snapshot.items, filters),
        hasMore: false,
        isFromCache: snapshot.isFromCache,
      );
    }
    final range = filters.range;
    try {
      final response = await api.getBeritaPage(
        edition: switch (filters.edition) {
          NewsEdition.latest => 'terbaru',
          NewsEdition.archive => 'arsip',
          NewsEdition.warnings => 'peringatan',
        },
        query: filters.query.trim(),
        category: filters.category == 'Semua' ? '' : filters.category.trim(),
        region: filters.region,
        start: range?.start,
        end: range?.end,
        page: page,
        perPage: perPage,
      );
      final records = <Map<String, dynamic>>[];
      for (final raw in response.items) {
        if (raw is! Map) {
          throw const FormatException('Format item berita tidak sesuai.');
        }
        final json = Map<String, dynamic>.from(raw);
        if (_isInactiveWarning(json)) continue;
        records.add(json);
      }
      return NewsPageResult(
        items: _uniqueNews(records)
            .map((json) => _parse(json, preview: true))
            .toList(),
        hasMore: response.hasMore,
      );
    } catch (error) {
      if (page > 1) {
        // The stored catalog is already shown from page 1; appending it here
        // would duplicate articles instead of loading the next server page.
        return NewsPageResult(items: const [], hasMore: false, error: error);
      }
      // Offline paging falls back to the stored catalog, which is labelled.
      final snapshot = await _offlineResult(error);
      return NewsPageResult(
        items: _applyQuery(snapshot.items, filters),
        hasMore: false,
        isFromCache: snapshot.isFromCache,
        error: snapshot.items.isEmpty ? error : null,
      );
    }
  }

  List<NewsItem> _applyQuery(List<NewsItem> items, NewsQuery filters) {
    final query = filters.query.trim().toLowerCase();
    return items.where((item) {
      if (item.edition != filters.edition) return false;
      if (filters.category != 'Semua' && item.category != filters.category) {
        return false;
      }
      if (!newsRegionMatches(item.region, filters.region)) return false;
      if (!newsDateMatches(
        item.eventAt,
        filters.range,
        bulletinDays: item.bulletinDays,
      )) {
        return false;
      }
      return query.isEmpty ||
          item.title.toLowerCase().contains(query) ||
          item.summary.toLowerCase().contains(query) ||
          item.body.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query) ||
          (item.source ?? '').toLowerCase().contains(query) ||
          (item.region ?? '').toLowerCase().contains(query);
    }).toList();
  }

  Future<NewsFeedSnapshot> loadPreview() async {
    final api = _api;
    if (api is! NewsPreviewApi) return load();
    try {
      final response = await api.getBeritaPreview();
      final records = _uniqueNews(response.cast<Map<String, dynamic>>());
      final recent = <Map<String, dynamic>>[];
      final items = <NewsItem>[];
      for (final record in records) {
        final item = _parse(record, preview: true);
        if (item.edition != NewsEdition.latest) continue;
        recent.add(record);
        items.add(item);
        if (items.length == 3) break;
      }
      var hasUpdates = false;
      try {
        final previous = await _localStore.readNewsPreview();
        await _localStore.saveNewsPreview(recent);
        hasUpdates = jsonEncode(previous) != jsonEncode(recent);
      } catch (_) {
        // Fresh summaries are usable even when SQLite is unavailable.
      }
      return NewsFeedSnapshot(
        items: items,
        isUsingFallback: false,
        isFromCache: false,
        hasUpdates: hasUpdates,
      );
    } catch (error) {
      try {
        final cached = await _localStore.readNewsPreview();
        if (cached != null) {
          return NewsFeedSnapshot(
            items: cached.map((item) => _parse(item, preview: true)).toList(),
            isUsingFallback: false,
            isFromCache: true,
            error: error,
          );
        }
      } catch (_) {
        // Fall back to the pre-existing offline catalog.
      }
      return _offlineResult(error);
    }
  }

  Future<NewsItem?> loadDetail(String id) async {
    final api = _api;
    if (api is! NewsPreviewApi) return null;
    try {
      final record = await api.getBeritaDetail(id);
      return record == null || _isInactiveWarning(record)
          ? null
          : _parse(record);
    } catch (_) {
      final cached = await _localStore.readNewsDetail(id);
      if (cached == null || _isInactiveWarning(cached)) rethrow;
      return _parse(cached);
    }
  }

  Future<NewsFeedSnapshot> load() async {
    late final List<Map<String, dynamic>> rawItems;
    late final List<NewsItem> items;
    try {
      final response = await _api.getBerita();
      final activeItems = <Map<String, dynamic>>[];
      for (final rawItem in response) {
        if (rawItem is! Map) {
          throw const FormatException('Format item berita tidak sesuai.');
        }
        final json = Map<String, dynamic>.from(rawItem);
        if (_isInactiveWarning(json)) continue;
        activeItems.add(json);
      }
      rawItems = _uniqueNews(activeItems).toList();
      items = rawItems.map(_parse).toList();
    } catch (error) {
      return _offlineResult(error);
    }

    final checkedAt = DateTime.now();
    var hasUpdates = true;
    try {
      hasUpdates = await _localStore.saveNewsIfChanged(
        rawItems,
        checkedAt: checkedAt,
      );
      return NewsFeedSnapshot(
        items: items,
        isUsingFallback: false,
        isFromCache: false,
        lastSyncedAt: checkedAt,
        hasUpdates: hasUpdates,
      );
    } catch (error) {
      // Display fresh server data even if SQLite could not persist it.
      return NewsFeedSnapshot(
        items: items,
        isUsingFallback: false,
        isFromCache: false,
        cacheWriteFailed: true,
        lastSyncedAt: checkedAt,
        error: error,
        hasUpdates: hasUpdates,
      );
    }
  }

  Future<NewsFeedSnapshot> _offlineResult(Object error) async {
    try {
      final cachedItems = await _localStore.readNews();
      final lastSyncedAt = await _localStore.readLastSync('news_last_sync');
      if (cachedItems.isNotEmpty || lastSyncedAt != null) {
        return NewsFeedSnapshot(
          items: _uniqueNews(
            cachedItems.where(
              (item) =>
                  !_isInactiveWarning(item) &&
                  !RegExp(r'^(media|antara|magma)-')
                      .hasMatch(item['id']?.toString() ?? '') &&
                  !(item['sumber']?.toString().toUpperCase().contains(
                        'MAGMA',
                      ) ??
                      false),
            ),
          ).map(_parse).toList(),
          isUsingFallback: false,
          isFromCache: true,
          lastSyncedAt: lastSyncedAt,
          error: error,
        );
      }
    } catch (_) {
      // Keep the original sync error; never present local examples as live news.
    }
    return NewsFeedSnapshot(
      items: const [],
      isUsingFallback: false,
      isFromCache: false,
      error: error,
    );
  }

  Iterable<Map<String, dynamic>> _uniqueNews(
    Iterable<Map<String, dynamic>> items,
  ) sync* {
    final ids = <String>{};
    final sourceIds = <String>{};
    for (final item in items) {
      final id = item['id']?.toString().trim() ?? '';
      final sourceId = item['sumber_id']?.toString().trim() ?? '';
      if (id.isEmpty) throw const FormatException('ID berita tidak valid.');
      if (ids.contains(id) ||
          (sourceId.isNotEmpty && !sourceIds.add(sourceId))) {
        continue;
      }
      ids.add(id);
      yield item;
    }
  }

  NewsItem _parse(Map<String, dynamic> json, {bool preview = false}) {
    final rawId = json['id'];
    final id = rawId?.toString().trim() ?? '';
    final category = json['kategori']?.toString().trim() ?? '';
    final title = json['judul']?.toString().trim() ?? '';
    final body = json['isi']?.toString().trim() ?? '';
    final excerpt = body.isNotEmpty || !preview
        ? body
        : json['ringkasan']?.toString().trim() ?? '';
    final published = DateTime.tryParse(
      json['waktu_publikasi']?.toString() ?? '',
    );
    if (id.isEmpty ||
        category.isEmpty ||
        title.isEmpty ||
        excerpt.isEmpty ||
        published == null) {
      throw const FormatException('Field berita wajib tidak valid.');
    }

    final categoryKey = category.toLowerCase();
    final type = json['jenis_konten']?.toString().trim();
    final contentType =
        const {'artikel', 'kejadian', 'peringatan'}.contains(type)
        ? type!
        : 'artikel';
    final accent =
        categoryKey.contains('erupsi') || categoryKey.contains('gunung')
        ? AppColors.eruption
        : categoryKey.contains('gempa') || categoryKey.contains('tsunami')
        ? const Color(0xFFB7791F)
        : categoryKey.contains('imbauan') || categoryKey.contains('bantuan')
        ? AppColors.teal
        : const Color(0xFFB7791F);
    final icon =
        categoryKey.contains('erupsi') || categoryKey.contains('gunung')
        ? Icons.landscape_rounded
        : categoryKey.contains('gempa') || categoryKey.contains('tsunami')
        ? Icons.waves_rounded
        : contentType == 'peringatan'
        ? Icons.warning_amber_rounded
        : Icons.newspaper_rounded;
    final summaryText = excerpt.replaceAll(RegExp(r'\s+'), ' ').trim();
    final summary = summaryText.length <= 180
        ? summaryText
        : '${summaryText.substring(0, 177)}…';
    final publishedAt = _formatPublicationDate(published);
    final source = _optionalString(json['sumber']);
    final imageUrl = _validImageUrl(json['gambar']);

    final expiresAt = DateTime.tryParse(
      json['waktu_berakhir']?.toString() ?? '',
    );
    return NewsItem(
      id: id,
      category: category,
      title: title,
      summary: summary,
      body: body,
      publishedAt: publishedAt,
      icon: icon,
      accent: accent,
      source: source,
      imageCaption: _optionalString(json['gambar_keterangan']),
      author: _optionalString(json['penulis']),
      contentType: contentType,
      edition: newsEdition(
        edition: json['edisi'],
        contentType: contentType,
        source: source,
        body: body,
      ),
      sourceUrl: _validHttpsUrl(json['url_sumber']),
      region: _optionalString(json['wilayah']),
      imageUrl: imageUrl,
      bulletinDays: bnpbBulletinDays(source, body),
      eventAt: DateTime.tryParse(json['waktu_kejadian']?.toString() ?? ''),
      expiresAt: expiresAt,
      retrievedAt: DateTime.tryParse(
        json['waktu_pengambilan']?.toString() ?? '',
      ),
    );
  }

  String _formatPublicationDate(DateTime published) {
    final localDate = published.toLocal();
    return '${localDate.day.toString().padLeft(2, '0')}-'
        '${localDate.month.toString().padLeft(2, '0')}-'
        '${localDate.year}';
  }

  bool _isInactiveWarning(Map<String, dynamic> json) {
    if (json['jenis_konten']?.toString() != 'peringatan') return false;
    final expiresAt = DateTime.tryParse(
      json['waktu_berakhir']?.toString() ?? '',
    );
    return expiresAt == null || !expiresAt.isAfter(DateTime.now());
  }

  String? _optionalString(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    return value.trim();
  }

  String? _validHttpsUrl(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.scheme != 'https') {
      return null;
    }
    return uri.toString();
  }

  String? _validImageUrl(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return null;
    }
    return uri.toString();
  }
}
