import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart' show NewsEdition;
import 'package:ranah_web/services/news_repository.dart';
import 'package:ranah_web/services/ranah_api_client.dart';

void main() {
  test('maps Laravel news to HomeStory and removes duplicate IDs', () async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/berita');
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            _news(id: 21, title: 'Pertama'),
            _news(id: 21, title: 'Duplikat ID')..['sumber_id'] = 'id-lain',
            _news(id: 23, title: 'Duplikat sumber')..['sumber_id'] = 'bnpb-21',
            _news(id: 22, title: 'Kedua', publication: '2026-10-25T12:00:00Z'),
          ],
        }),
        200,
      );
    });
    final repository = NewsRepository(
      client: RanahApiClient(
        client: client,
        baseUrl: 'http://localhost:8000/api',
      ),
    );
    addTearDown(repository.close);

    final stories = await repository.load();
    expect(stories.map((story) => story.id), ['22', '21']);
    final story = stories.last;
    expect(story.title, 'Pertama');
    expect(story.category, 'Banjir');
    expect(story.content, 'Isi berita dari backend.');
    expect(story.source, 'BNPB');
    expect(story.sourceId, 'bnpb-21');
    expect(story.region, 'Sumatera Barat');
    expect(story.sourceUrl, 'https://bnpb.go.id/berita/21');
    expect(story.imageUrl, 'http://localhost:8000/api/berita/21/gambar');
    expect(story.publishedAt, DateTime.parse('2026-10-24T10:30:00Z'));
    expect(story.eventAt, DateTime.parse('2026-10-24T08:00:00Z'));
    expect(story.expiresAt, isNull);
    expect(story.isApiRecord, isTrue);
    expect(story.date, '24 Oktober 2026');
  });

  test('requests a bounded Home preview and reads the body by ID', () async {
    final article = _news(id: 21, title: 'Informasi daerah');
    final summary = {...article, 'ringkasan': 'Ringkasan dari API.'}
      ..remove('isi');
    final repository = NewsRepository(
      client: RanahApiClient(
        baseUrl: 'http://localhost:8000/api',
        client: MockClient((request) async {
          if (request.url.path == '/api/berita') {
            expect(request.url.queryParameters, {
              'edisi': 'terbaru',
              'per_page': '3',
            });
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [summary],
              }),
              200,
            );
          }
          if (request.url.path == '/api/berita/99') {
            return http.Response('{}', 404);
          }
          expect(request.url.path, '/api/berita/21');
          return http.Response(
            jsonEncode({'success': true, 'data': article}),
            200,
          );
        }),
      ),
    );
    addTearDown(repository.close);

    final preview = (await repository.load(preview: true)).single;
    expect(preview.summary, 'Ringkasan dari API.');
    expect(preview.content, isEmpty);
    expect((await repository.loadDetail(preview.id))?.content, article['isi']);
    expect(await repository.loadDetail('99'), isNull);
  });

  test('pages filtered server results and keeps meta.has_more', () async {
    late Map<String, String> sent;
    final repository = NewsRepository(
      client: RanahApiClient(
        baseUrl: 'http://localhost:8000/api',
        client: MockClient((request) async {
          sent = request.url.queryParameters;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  ..._news(id: 7, title: 'Siaga banjir'),
                  'jenis_konten': 'peringatan',
                  'ringkasan': 'Ringkasan peringatan.',
                }..remove('isi'),
              ],
              'meta': {'edisi': 'peringatan', 'has_more': true},
            }),
            200,
          );
        }),
      ),
    );
    addTearDown(repository.close);

    final result = await repository.loadPage((
      edition: NewsEdition.warnings,
      query: ' banjir ',
      category: 'Banjir',
      region: 'Kota Padang',
      range: DateTimeRange(
        start: DateTime(2026, 10, 24),
        end: DateTime(2026, 10, 26),
      ),
    ), page: 2);

    expect(sent, {
      'edisi': 'peringatan',
      'per_page': '20',
      'page': '2',
      'q': 'banjir',
      'kategori': 'Banjir',
      'wilayah': 'Kota Padang',
      'mulai': '2026-10-24',
      'selesai': '2026-10-26',
    });
    expect(result.items.single.summary, 'Ringkasan peringatan.');
    expect(result.items.single.content, isEmpty);
    expect(result.hasMore, isTrue);
  });

  test('accepts successful empty response', () async {
    final repository = NewsRepository(
      client: RanahApiClient(
        client: MockClient(
          (_) async =>
              http.Response(jsonEncode({'success': true, 'data': []}), 200),
        ),
        baseUrl: 'http://localhost:8000/api',
      ),
    );
    addTearDown(repository.close);
    expect(await repository.load(), isEmpty);
  });

  test(
    'reports HTTP errors and does not silently use sample stories',
    () async {
      final repository = NewsRepository(
        client: RanahApiClient(
          client: MockClient((_) async => http.Response('Unavailable', 503)),
          baseUrl: 'http://localhost:8000/api',
        ),
      );
      addTearDown(repository.close);
      await expectLater(repository.load(), throwsA(isA<RanahApiException>()));
    },
  );

  test('reports network and timeout failures', () async {
    final networkRepository = NewsRepository(
      client: RanahApiClient(
        client: MockClient((_) async => throw http.ClientException('offline')),
        baseUrl: 'http://localhost:8000/api',
      ),
    );
    addTearDown(networkRepository.close);
    await expectLater(
      networkRepository.load(),
      throwsA(isA<RanahApiException>()),
    );

    final pending = Completer<http.Response>();
    final timeoutRepository = NewsRepository(
      client: RanahApiClient(
        client: MockClient((_) => pending.future),
        baseUrl: 'http://localhost:8000/api',
        timeout: const Duration(milliseconds: 10),
      ),
    );
    addTearDown(timeoutRepository.close);
    await expectLater(
      timeoutRepository.load(),
      throwsA(isA<RanahApiException>()),
    );
    pending.complete(http.Response('{}', 200));
  });

  test('rejects malformed records and unsafe source/image URLs', () async {
    final invalidSource = _news(id: 5, title: 'Catatan')
      ..['url_sumber'] = 'http://unsafe.example/source'
      ..['gambar'] = 'javascript:alert(1)';
    final repository = NewsRepository(
      client: RanahApiClient(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'success': true,
              'data': [invalidSource],
            }),
            200,
          ),
        ),
        baseUrl: 'http://localhost:8000/api',
      ),
    );
    addTearDown(repository.close);
    final story = (await repository.load()).single;
    expect(story.sourceUrl, isNull);
    expect(story.imageUrl, isNull);
    expect(story.isApiRecord, isTrue);
  });
}

Map<String, dynamic> _news({
  required int id,
  required String title,
  String publication = '2026-10-24T10:30:00Z',
}) => {
  'id': id,
  'judul': title,
  'kategori': 'Banjir',
  'jenis_konten': 'kejadian',
  'isi': 'Isi berita dari backend.',
  'gambar': 'http://localhost:8000/api/berita/21/gambar',
  'sumber': 'BNPB',
  'sumber_id': 'bnpb-$id',
  'url_sumber': 'https://bnpb.go.id/berita/$id',
  'wilayah': 'Sumatera Barat',
  'waktu_publikasi': publication,
  'waktu_kejadian': '2026-10-24T08:00:00Z',
  'waktu_berakhir': null,
  'waktu_pengambilan': '2026-10-24T11:00:00Z',
  'tingkat_kepentingan': 'normal',
  'status_publikasi': 'published',
};
