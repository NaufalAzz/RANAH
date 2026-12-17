import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:ranah_mobile/models/gunung_snapshot.dart';
import 'package:ranah_mobile/models/mobile_map_data.dart';
import 'package:ranah_mobile/pages/map_page.dart';
import 'package:ranah_mobile/services/gunung_repository.dart';
import 'package:ranah_mobile/services/mobile_location_provider.dart';
import 'package:ranah_mobile/services/mobile_map_repository.dart';

void main() {
  testWidgets(
    'manual pin resolves address and KRB without GPS accuracy or automatic routing',
    (tester) async {
      final repository = _FakeMapRepository();
      await tester.pumpWidget(
        MaterialApp(
          home: MapPage(
            repository: repository,
            gunungRepository: _FakeGunungRepository(),
            tilesEnabled: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pilih Manual'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FlutterMap));
      await tester.pumpAndSettle();
      expect(find.text('Titik pilihan manual'), findsOneWidget);
      expect(find.textContaining('Akurasi'), findsNothing);
      expect(find.text('Kota Padang'), findsOneWidget);
      expect(repository.addressCalls, 1);
      expect(repository.hazardCalls, 1);
      expect(find.byType(EvacuationPanel), findsNothing);
    },
  );

  for (final stalled in [false, true]) {
    testWidgets(
      'Siaga mobile ${stalled ? 'timeout' : 'service failure'} keeps GPS and waits for explicit routing',
      (tester) async {
        tester.view.physicalSize = const Size(390, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repository = _UnavailableMapRepository(stalled: stalled);
        await tester.pumpWidget(
          MaterialApp(
            home: MapPage(
              repository: repository,
              locationProvider: const _FakeLocationProvider(),
              gunungRepository: _FakeGunungRepository(),
              tilesEnabled: false,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(repository.hazardCalls, 0);
        await tester.tap(find.text('Temukan Lokasi Saya'));
        await tester.pump(const Duration(milliseconds: 300));
        if (stalled) {
          await tester.pump(const Duration(seconds: 41));
        }
        await tester.pumpAndSettle();
        expect(repository.hazardCalls, 1);
        expect(repository.addressCalls, 1);
        expect(repository.osmCalls, 0);
        expect(repository.routeCalls, 0);
        expect(find.text('GPS'), findsOneWidget);
        expect(find.text('Jalur Evakuasi'), findsOneWidget);
        expect(find.byType(EvacuationPanel), findsNothing);
        final markers = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
        expect(
          markers.markers.map((m) => m.point),
          contains(const LatLng(-0.91, 100.46)),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  test(
    'mobile hazard parser keeps KRB identities for the Siaga assessment',
    () {
      final result = MapHazardResult.fromEnvelope({
        'success': true,
        'data': {
          'bahaya': {
            'letusan_gunung_api': {
              'status': 'hasil_tersedia',
              'fitur': [
                {
                  'nama_gunung': 'G. Marapi',
                  'zona_krb': 'KRB II',
                  'tahun_peta': 2010,
                  'jarak_batas_meter': 1062,
                  'arah_keluar_derajat': 90,
                },
              ],
            },
          },
        },
      });
      expect(result.volcanoStatus, 'hasil_tersedia');
      expect(result.volcanoFeatures.single.volcanoName, 'G. Marapi');
      expect(result.volcanoFeatures.single.mapYear, 2010);
      expect(result.volcanoFeatures.single.distanceToBoundaryMeters, 1062);
      expect(result.volcanoFeatures.single.exitBearingDegrees, 90);
    },
  );

  testWidgets(
    'Siaga preview resolves the selected server ID and displays the recommendation',
    (tester) async {
      final repository = _SiagaRepository();
      await tester.pumpWidget(
        MaterialApp(
          home: MapPage(
            repository: _FakeMapRepository(),
            locationProvider: const _MarapiLocationProvider(),
            gunungRepository: repository,
            tilesEnabled: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Temukan Lokasi Saya'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Temukan Lokasi Saya'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Lokasi Anda masuk KRB II Gunung Marapi'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Lokasi Anda masuk KRB II Gunung Marapi'),
        findsOneWidget,
      );
      expect(repository.requestedId, 1);
      expect(
        find.textContaining('Arahan resmi untuk uji mobile.'),
        findsNothing,
      );
      expect(find.textContaining('Sumber: MAGMA Indonesia'), findsOneWidget);

      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Panduan'));
      await tester.tap(find.text('Panduan'));
      await tester.pumpAndSettle();
      expect(find.text('Siaga di Lokasi Saya'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'overview tap opens the matching server record with no device location',
    (tester) async {
      Map<String, dynamic>? opened;
      await tester.pumpWidget(
        MaterialApp(
          home: MapPage(
            repository: _FakeMapRepository(),
            locationProvider: const _FakeLocationProvider(),
            gunungRepository: _FakeGunungRepository(),
            tilesEnabled: false,
            onOpenReport: (record) => opened = record,
          ),
        ),
      );
      await tester.pumpAndSettle();
      MapController.of(tester.element(find.byType(MarkerLayer)))
          .move(const LatLng(-0.381, 100.473), 10);
      await tester.pumpAndSettle();
      final marker = find.byKey(const ValueKey('overview-volcano-marapi'));
      expect(
        tester
            .widget<Icon>(
              find.descendant(of: marker, matching: find.byType(Icon)),
            )
            .color,
        eruptionActivityColor('Level II'),
      );
      await tester.tap(find.byKey(const ValueKey('overview-volcano-marapi')));
      await tester.pumpAndSettle();
      expect(opened?['id'], 1);
      expect(opened?['nama'], 'Marapi');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'initial map shows 69 zoom-scaled volcano icons without KRB or permission',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _FakeMapRepository();
      await tester.pumpWidget(
        MaterialApp(
          home: MapPage(
            repository: repository,
            locationProvider: const _FakeLocationProvider(),
            gunungRepository: _FakeGunungRepository(),
            tilesEnabled: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final markers = tester
          .widget<MarkerLayer>(find.byType(MarkerLayer))
          .markers;
      expect(markers, hasLength(69));
      expect(find.byType(PolygonLayer), findsNothing);
      for (final reference in volcanoReferences.values) {
        expect(
          markers.map((marker) => marker.point),
          contains(LatLng(reference.latitude, reference.longitude)),
        );
      }
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      expect(find.text('Jalur Evakuasi'), findsNothing);
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      expect(map.options.initialCameraFit, isNotNull);
      final camera = MapCamera.of(tester.element(find.byType(MarkerLayer)));
      expect(camera.visibleBounds.contains(const LatLng(5, 95)), isTrue);
      expect(camera.visibleBounds.contains(const LatLng(-9, 140)), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'GeoJSON Point and Polygon coordinates use longitude, latitude order',
    () {
      final point = MapOsmFeature.fromJson(
        _osmFeature(id: 1, type: 'Point', coordinates: [100.46, -0.91]),
      );
      expect(point.point, const LatLng(-0.91, 100.46));

      final polygon = MapOsmFeature.fromJson(
        _osmFeature(
          id: 2,
          type: 'Polygon',
          coordinates: [
            [
              [100.4, -0.9],
              [100.5, -0.9],
              [100.5, -1.0],
              [100.4, -0.9],
            ],
          ],
        ),
      );
      expect(polygon.rings.single.first, const LatLng(-0.9, 100.4));
      expect(polygon.status, 'Referensi OpenStreetMap — Belum Diverifikasi');
    },
  );

  test('invalid OSM coordinates are rejected', () {
    expect(
      () => MapOsmFeature.fromJson(
        _osmFeature(id: 3, type: 'Point', coordinates: [300, 100]),
      ),
      throwsFormatException,
    );
  });

  testWidgets(
    'approved location plus route calculates one Laravel route',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _FakeMapRepository();
      await tester.pumpWidget(
        MaterialApp(
          home: MapPage(
            repository: repository,
            locationProvider: const _FakeLocationProvider(),
            gunungRepository: _FakeGunungRepository(),
            tilesEnabled: false,
          ),
        ),
      );
      expect(find.byType(MapPage), findsOneWidget);
      expect(find.byType(ListView), findsOneWidget);

      final locationButton = find.text('Temukan Lokasi Saya');
      await tester.tap(locationButton);
      await tester.pumpAndSettle();

      expect(repository.addressCalls, 1);
      expect(repository.hazardCalls, 1);
      expect(repository.osmCalls, 1);
      expect(repository.routeCalls, 1);
      expect(find.textContaining('1.50 km'), findsOneWidget);
      expect(find.textContaining('bukan panduan evakuasi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    skip: true /* QA-MAP-25: automatic routing is not connected to the Siaga flow; see docs/qa/MAP_SKIP_AUDIT.md */,
  );
}

Map<String, dynamic> _osmFeature({
  required int id,
  required String type,
  required dynamic coordinates,
}) => {
  'osm_id': id,
  'osm_type': type == 'Point' ? 'node' : 'way',
  'nama': 'Titik uji',
  'geometri': {'type': type, 'coordinates': coordinates},
  'status_verifikasi': 'Referensi OpenStreetMap — Belum Diverifikasi',
  'terverifikasi': false,
  'url_osm':
      'https://www.openstreetmap.org/${type == 'Point' ? 'node' : 'way'}/$id',
};

class _FakeLocationProvider implements MobileLocationProvider {
  const _FakeLocationProvider();
  @override
  Future<DeviceLocationFix> currentFix() async => DeviceLocationFix(
    latitude: -0.91,
    longitude: 100.46,
    accuracyMeters: 12,
    measuredAt: DateTime.utc(2026),
  );
}

class _FakeMapRepository implements MobileMapRepository {
  int addressCalls = 0;
  int hazardCalls = 0;
  int osmCalls = 0;
  int routeCalls = 0;

  @override
  Future<MapAddress> lookupAddress(DeviceCoordinates location) async {
    addressCalls++;
    return const MapAddress(regency: 'Kota Padang', province: 'Sumatera Barat');
  }

  @override
  Future<MapHazardResult> analyze(DeviceCoordinates location) async {
    hazardCalls++;
    return const MapHazardResult(
      volcanoStatus: 'hasil_tersedia',
      volcanoFeatures: [
        EruptionKrbFeature(
          volcanoName: 'Marapi',
          zone: 'KRB II',
          mapYear: 2010,
        ),
      ],
      items: [
        MapHazardItem(
          name: 'Gempa bumi',
          status: 'no_data',
          explanation: 'Data tidak tersedia.',
        ),
      ],
    );
  }

  @override
  Future<MapOsmDataset> loadOsm() async {
    osmCalls++;
    return MapOsmDataset(
      features: [
        MapOsmFeature.fromJson(
          _osmFeature(
            id: 13457200557,
            type: 'Point',
            coordinates: [100.46, -0.91],
          ),
        ),
        MapOsmFeature.fromJson(
          _osmFeature(
            id: 1137161464,
            type: 'Polygon',
            coordinates: [
              [
                [100.4, -0.9],
                [100.5, -0.9],
                [100.5, -1.0],
                [100.4, -0.9],
              ],
            ],
          ),
        ),
      ],
    );
  }

  @override
  Future<WalkingRoute> route(
    DeviceCoordinates location,
    MapOsmFeature destination,
  ) async {
    routeCalls++;
    return WalkingRoute(
      coordinates: const [LatLng(-0.91, 100.46), LatLng(-0.92, 100.47)],
      distanceMeters: 1500,
      durationSeconds: 1200,
      destinationId: destination.id,
      destinationName: destination.name,
      warning: 'Simulasi rute; bukan panduan evakuasi.',
    );
  }

  @override
  void close() {}
}

class _UnavailableMapRepository extends _FakeMapRepository {
  _UnavailableMapRepository({required this.stalled});
  final bool stalled;

  @override
  Future<MapHazardResult> analyze(DeviceCoordinates location) {
    hazardCalls++;
    if (stalled) return Completer<MapHazardResult>().future;
    return Future.error(Exception('HTTP 503'));
  }
}

class _FakeGunungRepository extends GunungRepository {
  @override
  Future<GunungListSnapshot> syncGunung() async => const GunungListSnapshot(
    items: [
      {
        'id': 1,
        'nama': 'Marapi',
        'provinsi': 'Sumatera Barat',
        'status_aktivitas': 'Level II (Waspada)',
      },
    ],
    lastCheckedAt: null,
    isFromCache: false,
  );
}

class _SiagaRepository extends _FakeGunungRepository {
  int? requestedId;
  @override
  Future<GunungDetailSnapshot> syncDetail(int id) async {
    requestedId = id;
    return const GunungDetailSnapshot(
      data: {
        'gunung': {
          'id': 1,
          'nama': 'Marapi',
          'status_aktivitas': 'Level II (Waspada)',
        },
        'laporan': [
          {
            'rekomendasi': 'Panduan lama dari data lokal.',
            'sumber': 'Data lokal',
          },
          {
            'rekomendasi': 'Arahan resmi untuk uji mobile.',
            'sumber': 'MAGMA Indonesia',
            'periode_waktu': '00:00-24:00 WIB',
          },
        ],
      },
      lastCheckedAt: null,
      isFromCache: false,
    );
  }
}

class _MarapiLocationProvider implements MobileLocationProvider {
  const _MarapiLocationProvider();
  @override
  Future<DeviceLocationFix> currentFix() async => DeviceLocationFix(
    latitude: -0.381,
    longitude: 100.473,
    accuracyMeters: 15,
    measuredAt: DateTime.now(),
  );
}
