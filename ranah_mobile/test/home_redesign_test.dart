import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:ranah_mobile/models/news_item.dart';
import 'package:ranah_mobile/pages/home_page.dart';
import 'package:ranah_mobile/pages/weather_detail_page.dart';
import 'package:ranah_mobile/theme/app_theme.dart';

import 'test_helpers.dart';

const _forecast = HomeForecast(
  location: 'Pasar Ambacang, Kota Padang',
  condition: 'Berawan',
  temperature: 25,
  humidity: 91,
  windSpeed: 2.7,
  areaLabel: 'Padang, Sumbar',
  nextCondition: 'Udara Kabur',
  nextTemperature: 24,
);

NewsItem _news(int index) => NewsItem(
  id: '$index',
  category: 'Cuaca ekstrem',
  title: 'Judul berita $index',
  summary: '',
  body: '',
  publishedAt: '2026-12-0$index',
  icon: Icons.article,
  accent: Colors.blue,
);

Widget _home({
  List<NewsItem> items = const [],
  ThemeData? theme,
  TextScaler textScaler = TextScaler.noScaling,
}) => MaterialApp(
  theme: theme ?? AppTheme.light,
  home: MediaQuery(
    data: MediaQueryData(textScaler: textScaler, disableAnimations: true),
    child: Scaffold(
      body: HomePage(
        forecast: Future.value(_forecast),
        volcanoes: Future.value(const []),
        onOpenNews: (_) {},
        items: items,
      ),
    ),
  ),
);

void main() {
  setUp(setUpPhoneMocks);

  testWidgets(
    'Weather keeps the forecast on cancel and until a new place loads',
    (tester) async {
      final next = Completer<HomeForecast>();
      var accepted = false;
      var reloads = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: WeatherDetailPage(
              forecast: Future.value(_forecast),
              onPickPlace: () async => accepted,
              onRetry: () {
                reloads++;
                return next.future;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final picker = find.byTooltip('Pilih lokasi cuaca');
      await tester.tap(picker);
      await tester.pumpAndSettle();
      expect(reloads, 0);
      expect(find.text('Padang, Sumbar'), findsOneWidget);

      accepted = true;
      await tester.tap(picker);
      await tester.pumpAndSettle();
      expect(reloads, 1);
      expect(find.text('Memperbarui prakiraan…'), findsOneWidget);
      expect(find.text('Padang, Sumbar'), findsOneWidget);
      next.complete(
        const HomeForecast(
          location: 'Bukittinggi',
          condition: 'Cerah',
          temperature: 22,
          humidity: 80,
          windSpeed: 2,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bukittinggi'), findsOneWidget);
      expect(find.text('22°'), findsOneWidget);
      expect(find.text('Padang, Sumbar'), findsNothing);
    },
  );

  testWidgets('Home is a utility screen without the editorial hero', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_home());
    await tester.pumpAndSettle();

    expect(find.byType(LandscapeIntro), findsNothing);
    expect(find.text('PLATFORM SIAGA BENCANA INDONESIA'), findsNothing);
    expect(find.text('Satu layar untuk kesiapsiagaan bencana.'), findsNothing);
    expect(find.text('25°'), findsOneWidget);
    expect(find.text('BERAWAN'), findsOneWidget);
    expect(find.textContaining('Kelembapan 91%'), findsOneWidget);
    expect(find.text('Peta Risiko & Simulasi Rute'), findsOneWidget);
    expect(find.text('Aktivitas Gunung Api'), findsOneWidget);
    expect(find.text('Kontak Darurat'), findsOneWidget);
    expect(find.text('PVMBG'), findsOneWidget);
    expect(find.text('Semua'), findsOneWidget);
    expect(find.text('Berita terbaru'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('News list caps at three articles', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _home(items: [for (var i = 1; i <= 5; i++) _news(i)]),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Judul berita 3'), 200);
    expect(find.text('Judul berita 1'), findsOneWidget);
    expect(find.text('Judul berita 3'), findsOneWidget);
    expect(find.text('Judul berita 4'), findsNothing);
    expect(find.text('Judul berita 5'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.3, 1.5]) {
    testWidgets('Home reflows at ${scale}x text without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _home(items: [_news(1)], textScaler: TextScaler.linear(scale)),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -500));
      await tester.pumpAndSettle();

      expect(find.text('Aktivitas Gunung Api'), findsOneWidget);
      expect(find.text('Kontak Darurat'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Dark theme renders the same utility tiles', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_home(theme: AppTheme.dark, items: [_news(1)]));
    await tester.pumpAndSettle();

    expect(find.text('25°'), findsOneWidget);
    expect(find.text('BERAWAN'), findsOneWidget);
    expect(find.text('Peta Risiko & Simulasi Rute'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Unavailable weather keeps a one-line retry strip', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: HomePage(
            forecast: Future.value(
              const HomeForecast.notice('Prakiraan kedaluwarsa'),
            ),
            onOpenNews: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Prakiraan kedaluwarsa'), findsOneWidget);
    expect(find.text('Muat ulang'), findsOneWidget);
    expect(find.text('Prakiraan berikutnya'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
