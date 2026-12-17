import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

void main() {
  test('Google Maps uses the pin and starts navigation only for GPS', () {
    const pin = LatLng(-.3473, 100.5044);
    for (final source in RanahMapLocationSource.values) {
      final url = RanahGoogleMapsLauncher.directions(pin, const [
        pin,
        LatLng(-.305, 100.51),
        LatLng(-.28, 100.52),
        LatLng(-.26, 100.53),
      ], source);
      expect(url.queryParameters['origin'], '-0.34730,100.50440');
      expect(
        url.queryParameters['dir_action'],
        source == RanahMapLocationSource.gps ? 'navigate' : null,
      );
      expect(url.queryParameters['waypoints']!.split('|'), hasLength(2));
    }
    final offRoad = RanahGoogleMapsLauncher.directions(pin, const [
      LatLng(-.31, 100.51),
      LatLng(-.28, 100.52),
    ], RanahMapLocationSource.manual);
    expect(offRoad.queryParameters['origin'], '-0.34730,100.50440');
    expect(offRoad.queryParameters['destination'], '-0.28000,100.52000');
    expect(offRoad.queryParameters['waypoints'], isNull);
  });
  testWidgets('Marapi: analisis eksplisit, jalan luring dan titik luar KRB', (
    tester,
  ) async {
    final session = RanahSimulationController()..toggle();
    final advisor = RanahEvacuationAdvisorService();
    addTearDown(session.dispose);
    addTearDown(advisor.dispose);
    expect(session.takeEvacuationRequest(), isFalse);
    session.requestEvacuation();
    expect(session.takeEvacuationRequest(), isTrue);
    expect(session.takeEvacuationRequest(), isFalse);
    final requests = <Uri>[];
    var status = 'Level I (Normal)';
    Future<void> analyze(LatLng point, bool simulated) => http.runWithClient(
      () => advisor.analyze(
        origin: point,
        source: simulated
            ? RanahMapLocationSource.simulation
            : RanahMapLocationSource.manual,
        readStatus: (_) async =>
            (status: status, recommendation: null as String?),
      ),
      () => MockClient((request) async {
        requests.add(request.url);
        return http.Response('', 503);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EvacuationPanel(advisor: advisor, onAnalyze: () {}),
          ),
        ),
      ),
    );
    await tester.runAsync(() => analyze(session.simulatedUserPosition, true));
    await tester.pump();
    expect(find.textContaining('KRB II'), findsOneWidget);
    expect(find.textContaining('Level IV (Awas)'), findsOneWidget);
    expect(find.textContaining('Arah '), findsWidgets);
    expect(
      requests.where((uri) => uri.host == 'router.project-osrm.org'),
      isNotEmpty,
    );
    requests.clear();
    await tester.runAsync(
      () => analyze(const LatLng(-.303085, 100.370619), false),
    );
    await tester.pump();
    expect(
      requests.where((uri) => uri.host == 'router.project-osrm.org'),
      isEmpty,
    );
    expect(find.textContaining('DI LUAR ZONA KRB'), findsOneWidget);
    expect(find.textContaining('Rute Evakuasi & Panduan AI'), findsNothing);
    const lawang = LatLng(-.3473, 100.5044);
    await tester.runAsync(() => analyze(lawang, false));
    await tester.pump();
    expect(find.textContaining('Mulai Navigasi'), findsNothing);
    expect(requests.where((u) => u.host == 'router.project-osrm.org'), isEmpty);
    for (final level in ['II', 'III', 'IV']) {
      status = 'Level $level';
      await tester.runAsync(() => analyze(lawang, false));
      await tester.pump();
      expect(find.textContaining('Arah Baso (Luar KRB)'), findsOneWidget);
      expect(find.textContaining('Mulai Navigasi'), findsOneWidget);
    }
    advisor.clear();
    await tester.pump();
    expect(find.text('Tampilkan Jalur Evakuasi'), findsOneWidget);
  });
}
