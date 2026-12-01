import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ranah_mobile/services/api_service.dart';
import 'package:ranah_mobile/services/complaint_api.dart';

void main() {
  Future<ComplaintSubmissionReceipt> submit(
    ApiService api, {
    List<XFile> files = const [],
  }) => api.submitComplaint(
    reporterName: 'Pelapor QA',
    phoneNumber: '081234567890',
    category: 'Banjir',
    location: 'Lokasi uji',
    description: 'Laporan pengujian saja.',
    consented: true,
    attachments: files,
  );

  test(
    'mobile upload sends in-memory photo bytes and checks confirmed receipt',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/pengaduan');
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data'),
        );
        final body = latin1.decode(request.bodyBytes);
        expect(body, contains('filename="foto.jpg"'));
        expect(body, contains('PHOTO_BYTES'));
        expect(body, contains('name="submission_key"'));
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'id': 42, 'waktu_pengaduan': '2026-11-30T01:00:00Z'},
          }),
          201,
        );
      });
      addTearDown(client.close);
      final api = ApiService(
        client: client,
        apiBaseUrl: 'http://localhost/api',
      );

      final receipt = await submit(
        api,
        files: [
          XFile.fromData(
            Uint8List.fromList(ascii.encode('PHOTO_BYTES')),
            name: 'foto.jpg',
            path: 'foto.jpg',
          ),
        ],
      );
      expect(receipt.id, 42);
      expect(receipt.receivedAt, DateTime.utc(2026, 11, 30, 1));
    },
  );

  test('mobile 422 exposes field errors without losing their names', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'errors': {
            'nomor_telepon': ['Nomor perlu diperiksa.'],
          },
        }),
        422,
      ),
    );
    addTearDown(client.close);

    await expectLater(
      submit(ApiService(client: client, apiBaseUrl: 'http://localhost/api')),
      throwsA(
        isA<ComplaintApiException>().having(
          (e) => e.fieldErrors['nomor_telepon'],
          'field error',
          'Nomor perlu diperiksa.',
        ),
      ),
    );
  });

  for (final status in [200, 429, 500]) {
    test('mobile status $status never reports success', () async {
      final client = MockClient((_) async => http.Response('{}', status));
      addTearDown(client.close);
      await expectLater(
        submit(ApiService(client: client, apiBaseUrl: 'http://localhost/api')),
        throwsA(isA<ComplaintApiException>()),
      );
    });
  }

  test('mobile invalid receipt never reports success', () async {
    final client = MockClient(
      (_) async => http.Response('{"success":true,"data":{}}', 201),
    );
    addTearDown(client.close);
    await expectLater(
      submit(ApiService(client: client, apiBaseUrl: 'http://localhost/api')),
      throwsA(isA<ComplaintApiException>()),
    );
  });

  test('mobile uncertain retry keeps the same submission key', () async {
    final keys = <String>[];
    final client = MockClient((request) async {
      final body = latin1.decode(request.bodyBytes);
      keys.add(
        RegExp('name="submission_key"\\r\\n\\r\\n([a-f0-9]{32})')
            .firstMatch(body)!
            .group(1)!,
      );
      return http.Response('{}', 503);
    });
    addTearDown(client.close);
    final api = ApiService(client: client, apiBaseUrl: 'http://localhost/api');
    await expectLater(submit(api), throwsA(isA<ComplaintApiException>()));
    await expectLater(submit(api), throwsA(isA<ComplaintApiException>()));
    expect(keys, hasLength(2));
    expect(keys[0], keys[1]);
  });
}
