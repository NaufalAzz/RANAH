import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_web/models/gunung_data.dart';
import 'package:ranah_web/pages/volcanic_activity_page.dart';

void main() {
  const longName =
      'Gunung dengan nama panjang untuk menguji susunan daftar yang responsif';
  final records = [
    const GunungRecord(
      id: 1,
      nama: 'Gunung Marapi',
      kabupaten: 'Agam dan Tanah Datar',
      provinsi: 'Sumatera Barat',
      statusAktivitas: 'Level IV - Awas',
      sumberData: 'Sumber API untuk data uji',
    ),
    const GunungRecord(
      id: 2,
      nama: longName,
      statusAktivitas: 'Level II - Waspada',
    ),
    const GunungRecord(id: 3, nama: 'Gunung Tanpa Status'),
    for (var index = 0; index < 12; index++)
      GunungRecord(
        id: 10 + index,
        nama: 'Gunung Contoh $index',
        statusAktivitas: 'Level II - Waspada',
      ),
  ];

  testWidgets(
    'list handles small, tablet, and desktop widths and opens selected ID',
    (tester) async {
      int? selectedId;
      var openedMap = false;
      for (final size in [
        const Size(390, 844),
        const Size(768, 1024),
        const Size(1440, 900),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VolcanicActivityPage(
                onBack: () {},
                onViewReport: (gunung) => selectedId = gunung.id,
                gunung: records,
                isLoading: false,
                error: null,
                onRetry: () {},
                onOpenMap: () => openedMap = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Gunung Marapi'), findsOneWidget);
        expect(find.text(longName), findsOneWidget);
        expect(find.text('Lokasi administratif belum tersedia'), findsWidgets);
        expect(find.text('Status aktivitas belum tersedia'), findsOneWidget);
        expect(tester.takeException(), isNull);

        if (size.width == 1440) {
          final mapButton = find.text('Buka peta interaktif');
          await tester.ensureVisible(mapButton);
          await tester.tap(mapButton);
          expect(openedMap, isTrue);

          final search = find.byType(TextField);
          await tester.enterText(search, 'sumatera barat');
          await tester.pump();
          expect(
            find.byKey(const ValueKey('activity-level-4')),
            findsOneWidget,
          );

          final waspada = find.widgetWithText(ChoiceChip, 'Waspada · 13');
          await tester.ensureVisible(waspada);
          await tester.tap(waspada);
          await tester.pumpAndSettle();
          expect(find.text('Gunung Marapi'), findsNothing);
          expect(find.text(longName), findsNothing);

          await tester.enterText(search, '');
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('activity-level-2')),
            findsOneWidget,
          );
          expect(find.text(longName), findsOneWidget);
          expect(find.text('Gunung Marapi'), findsNothing);

          final all = find.widgetWithText(ChoiceChip, 'Semua · 15');
          await tester.ensureVisible(all);
          await tester.tap(all);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('activity-level-unknown')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }

        if (size.width == 390) {
          final secondReportButton = find.text('Lihat Laporan').at(1);
          await tester.ensureVisible(secondReportButton);
          await tester.tap(secondReportButton);
          expect(selectedId, 2);
        }
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );
}
