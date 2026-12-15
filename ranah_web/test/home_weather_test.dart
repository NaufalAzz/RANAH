import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:ranah_web/models/bmkg_notification.dart';
import 'package:ranah_web/pages/home_page.dart';
import 'package:ranah_web/services/notifications_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/reduce_motion.dart';

void main() {
  testWidgets('Home legend wraps at 130% on a compact viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.3)),
          child: child!,
        ),
        home: HomePage(onStoryTap: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('IV Awas'), findsOneWidget);
    expect(find.text('I Normal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Home uses next BMKG interval and labels stale data', (
    tester,
  ) async {
    var opened = false;
    SharedPreferences.setMockInitialValues({});
    reduceMotionForTest(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          forecastRepository: _Forecast(),
          onWeather: () => opened = true,
          onStoryTap: (_) {},
          stories: const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pasar Ambacang, Kota Padang'), findsOneWidget);
    expect(find.text('26°C'), findsWidgets);
    expect(find.text('Berawan'), findsWidgets);
    expect(find.textContaining('Data tersimpan'), findsOneWidget);
    expect(find.textContaining('Kelembapan 82%'), findsOneWidget);
    expect(find.textContaining('Angin 9.5 km/jam'), findsOneWidget);
    expect(find.textContaining('Prakiraan '), findsWidgets);
    expect(find.textContaining('Sumber: BMKG'), findsOneWidget);
    expect(find.textContaining('Interval lama'), findsNothing);
    final strip = find.byType(HomeWeatherStrip);
    await tester.ensureVisible(strip);
    await tester.pumpAndSettle();
    await tester.tap(strip);
    expect(opened, isTrue);
  });
}

class _Forecast implements BmkgForecastRepository {
  static const _area = BmkgWeatherArea(
    adm4: '13.71.09.1001',
    village: 'Pasar Ambacang',
    district: 'Kuranji',
    city: 'Kota Padang',
    province: 'Sumatera Barat',
  );

  @override
  Future<List<BmkgWeatherArea>> loadWeatherAreas() async => [_area];

  @override
  Future<BmkgWeatherForecast> loadWeatherForecast(String adm4) async {
    expect(adm4, _area.adm4);
    final now = DateTime.now().toUtc();
    BmkgWeatherInterval interval(int hours, String condition) {
      final time = now.add(Duration(hours: hours));
      return BmkgWeatherInterval(
        localTime: time,
        utcTime: time,
        condition: condition,
        temperature: 26,
        humidity: 82,
        windSpeed: 9.5,
      );
    }

    return BmkgWeatherForecast(
      area: _area,
      intervals: [
        interval(4, 'Hujan'),
        interval(-1, 'Interval lama'),
        interval(1, 'Berawan'),
      ],
      analysisAt: now.subtract(const Duration(hours: 19)),
      status: 'data_lama',
      isStale: true,
    );
  }
}
