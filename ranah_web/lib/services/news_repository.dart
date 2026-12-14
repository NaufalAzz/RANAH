import 'package:ranah_accessibility/ranah_accessibility.dart'
    show bnpbBulletinDays, newsDayRangeLabel, newsEdition, NewsEdition;

import 'package:flutter/material.dart' show DateTimeRange;

import '../data/home_stories.dart';
import 'ranah_api_client.dart';

/// Filters the Berita catalog applies on the server, so pagination never
/// hides a match that was not loaded yet.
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

class NewsPageResult {
  const NewsPageResult({required this.items, required this.hasMore});

  final List<HomeStory> items;
  final bool hasMore;
}

class NewsRepository {
  NewsRepository({RanahApiClient? client})
    : _client = client ?? RanahApiClient();

  final RanahApiClient _client;

  Future<NewsPageResult> loadPage(
    NewsQuery filters, {
    int page = 1,
    int perPage = 20,
  }) async {
    final range = filters.range;
    String day(DateTime value) =>
        '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
    final response = await _client.getJson(
      'berita',
      queryParameters: {
        'edisi': switch (filters.edition) {
          NewsEdition.latest => 'terbaru',
          NewsEdition.archive => 'arsip',
          NewsEdition.warnings => 'peringatan',
        },
        'per_page': '$perPage',
        'page': '$page',
        if (filters.query.trim().isNotEmpty) 'q': filters.query.trim(),
        if (filters.category != 'Semua') 'kategori': filters.category,
        if (filters.region.trim().isNotEmpty) 'wilayah': filters.region.trim(),
        if (range != null) 'mulai': day(range.start),
        if (range != null) 'selesai': day(range.end),
      },
    );
    if (response['success'] != true || response['data'] is! List) {
      throw const RanahApiException(
        'Format daftar berita dari API tidak sesuai.',
      );
    }

    final ids = <String>{};
    final sourceIds = <String>{};
    final stories = <HomeStory>[];
    for (final raw in response['data'] as List) {
      if (raw is! Map) {
        throw const FormatException('Item berita dari API bukan objek JSON.');
      }
      final story = _mapStory(Map<String, dynamic>.from(raw), preview: true);
      final sourceId = story.sourceId;
      if (ids.contains(story.id) ||
          (sourceId != null && !sourceIds.add(sourceId))) {
        continue;
      }
      ids.add(story.id);
      stories.add(story);
    }
    final meta = response['meta'];
    return NewsPageResult(
      items: List.unmodifiable(stories),
      hasMore: meta is Map && meta['has_more'] == true,
    );
  }

  Future<List<HomeStory>> load({bool preview = false}) async {
    final response = await _client.getJson(
      'berita',
      queryParameters: preview
          ? const {'edisi': 'terbaru', 'per_page': '3'}
          : null,
    );
    if (response['success'] != true || response['data'] is! List) {
      throw const RanahApiException(
        'Format daftar berita dari API tidak sesuai.',
      );
    }

    final ids = <String>{};
    final sourceIds = <String>{};
    final stories = <HomeStory>[];
    for (final raw in response['data'] as List) {
      if (raw is! Map) {
        throw const FormatException('Item berita dari API bukan objek JSON.');
      }
      final story = _mapStory(Map<String, dynamic>.from(raw), preview: preview);
      final sourceId = story.sourceId;
      if (ids.contains(story.id) ||
          (sourceId != null && !sourceIds.add(sourceId))) {
        continue;
      }
      ids.add(story.id);
      stories.add(story);
    }
    stories.sort(
      (a, b) => (b.publishedAt ?? DateTime(0)).compareTo(
        a.publishedAt ?? DateTime(0),
      ),
    );
    return List.unmodifiable(stories);
  }

  Future<HomeStory?> loadDetail(String id) async {
    try {
      final response = await _client.getJson(
        'berita/${Uri.encodeComponent(id)}',
      );
      final data = response['data'];
      if (response['success'] != true ||
          data is! Map<String, dynamic> ||
          _text(data['id']) != id) {
        throw const FormatException('Identitas detail berita tidak sesuai.');
      }
      return _mapStory(data);
    } on RanahApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  void close() => _client.close();

  HomeStory _mapStory(Map<String, dynamic> json, {bool preview = false}) {
    final id = _text(json['id']);
    final title = _text(json['judul']);
    final category = _text(json['kategori']);
    final body = _text(json['isi']);
    final excerpt = body ?? (preview ? _text(json['ringkasan']) : null);
    final publishedAt = DateTime.tryParse(_text(json['waktu_publikasi']) ?? '');
    if (id == null ||
        title == null ||
        category == null ||
        excerpt == null ||
        publishedAt == null) {
      throw const FormatException('Field wajib berita dari API tidak valid.');
    }

    final categoryKey = category.toLowerCase();
    final accent =
        categoryKey.contains('erupsi') || categoryKey.contains('gunung')
        ? 0xFFC93D3D
        : categoryKey.contains('gempa') || categoryKey.contains('tsunami')
        ? 0xFFB7791F
        : categoryKey.contains('imbauan') || categoryKey.contains('bantuan')
        ? 0xFF087F83
        : 0xFFB7791F;
    final summary = excerpt.replaceAll(RegExp(r'\s+'), ' ').trim();
    final source = _text(json['sumber']);
    final bulletinDays = bnpbBulletinDays(source, body ?? '');
    return HomeStory(
      id: id,
      category: category,
      title: title,
      date: bulletinDays == null
          ? _formatDate(publishedAt)
          : newsDayRangeLabel(bulletinDays),
      image: '',
      color: accent,
      summary: summary.length <= 180
          ? summary
          : '${summary.substring(0, 177)}\u2026',
      content: body ?? '',
      source: source,
      imageCaption: _text(json['gambar_keterangan']),
      author: _text(json['penulis']),
      imageUrl: _safeUrl(json['gambar'], requireHttps: false),
      sourceUrl: _safeUrl(json['url_sumber'], requireHttps: true),
      edition: newsEdition(
        edition: json['edisi'],
        contentType: _text(json['jenis_konten']),
        source: source,
        body: body ?? '',
      ),
      region: _text(json['wilayah']),
      sourceId: _text(json['sumber_id']),
      contentType: _text(json['jenis_konten']),
      publishedAt: publishedAt,
      bulletinDays: bulletinDays,
      eventAt: DateTime.tryParse(_text(json['waktu_kejadian']) ?? ''),
      expiresAt: DateTime.tryParse(_text(json['waktu_berakhir']) ?? ''),
      retrievedAt: DateTime.tryParse(_text(json['waktu_pengambilan']) ?? ''),
      importance: _text(json['tingkat_kepentingan']),
      publicationStatus: _text(json['status_publikasi']),
      isApiRecord: true,
    );
  }

  String? _text(dynamic value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }

  String? _safeUrl(dynamic value, {required bool requireHttps}) {
    final uri = Uri.tryParse(_text(value) ?? '');
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return null;
    }
    if (requireHttps
        ? uri.scheme != 'https'
        : !{'http', 'https'}.contains(uri.scheme)) {
      return null;
    }
    return uri.toString();
  }

  String _formatDate(DateTime value) {
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')} ${months[local.month - 1]} ${local.year}';
  }
}
