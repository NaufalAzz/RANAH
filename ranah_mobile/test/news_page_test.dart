import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_mobile/data/sample_news.dart';
import 'package:ranah_mobile/models/news_item.dart';
import 'package:ranah_mobile/pages/news_page.dart';

void main() {
  testWidgets('news search, category filter, detail and back work', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NewsPage(items: sampleNews)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Berita Kebencanaan'), findsOneWidget);
    expect(
      find.text('Contoh: Kenali informasi resmi aktivitas gunung api'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'kebutuhan');
    await tester.pumpAndSettle();
    expect(
      find.text('Contoh: Siapkan kebutuhan untuk keadaan darurat'),
      findsOneWidget,
    );
    expect(
      find.text('Contoh: Kenali informasi resmi aktivitas gunung api'),
      findsNothing,
    );

    await _tapCategory(tester, 'Erupsi');
    expect(
      find.text('Berita tidak ditemukan. Coba kata kunci atau kategori lain.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(
      find.text('Contoh: Kenali informasi resmi aktivitas gunung api'),
      findsOneWidget,
    );
    expect(
      find.text('Contoh: Siapkan kebutuhan untuk keadaan darurat'),
      findsNothing,
    );

    await tester.enterText(find.byType(TextField), 'resmi');
    await tester.pumpAndSettle();
    final exampleTitle = find.text(
      'Contoh: Kenali informasi resmi aktivitas gunung api',
    );
    await tester.scrollUntilVisible(
      exampleTitle,
      180,
      scrollable: _newsScrollable().first,
    );
    await tester.tap(exampleTitle);
    await tester.pumpAndSettle();
    expect(find.text('Sumber: belum dicantumkan'), findsOneWidget);
    expect(
      find.textContaining('Artikel ini merupakan contoh konten edukasi'),
      findsOneWidget,
    );

    await tester.tap(find.text('Kembali'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.text('Berita Kebencanaan'), findsOneWidget);
    expect(
      find.text('Contoh: Kenali informasi resmi aktivitas gunung api'),
      findsOneWidget,
    );
    expect(
      find.text('Contoh: Siapkan kebutuhan untuk keadaan darurat'),
      findsNothing,
    );
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'resmi',
    );
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();

    await _tapCategory(tester, 'Pengungsian');
    expect(
      find.text('Contoh: Siapkan kebutuhan untuk keadaan darurat'),
      findsOneWidget,
    );
    expect(
      find.text('Contoh: Cari tahu jalur evakuasi di sekitar Anda'),
      findsNothing,
    );

    // Chips narrow to the selected category, so reset to Semua first.
    await _tapCategory(tester, 'Semua');
    await _tapCategory(tester, 'Bantuan');
    expect(
      find.text('Contoh: Cari tahu jalur evakuasi di sekitar Anda'),
      findsOneWidget,
    );
    expect(
      find.text('Contoh: Siapkan kebutuhan untuk keadaan darurat'),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('category, region and date filters combine against news data', (
    tester,
  ) async {
    final items = [
      _filterItem('1', 'Banjir Agam 5 Mei', 'Banjir', 'Agam', 5),
      _filterItem('2', 'Banjir Padang 5 Mei', 'Banjir', 'Padang', 5),
      _filterItem('3', 'Longsor Agam 5 Mei', 'Longsor', 'Agam', 5),
      _filterItem('4', 'Banjir Agam 6 Mei', 'Banjir', 'Agam', 6),
    ];
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NewsPage(items: items)),
      ),
    );
    await tester.pumpAndSettle();

    await _tapCategory(tester, 'Banjir');
    await tester.tap(find.byKey(const ValueKey('news-region-filter')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Agam',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agam').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('news-date-range')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    final dateInputs = find.descendant(
      of: find.byType(DateRangePickerDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(dateInputs.first, '06/05/2026');
    await tester.enterText(dateInputs.last, '08/05/2026');
    await tester.tap(find.text('Terapkan').last);
    await tester.pumpAndSettle();
    expect(find.text('06/05/2026 – 08/05/2026'), findsOneWidget);
    expect(find.text('Banjir Agam 6 Mei'), findsOneWidget);
    expect(find.text('Banjir Padang 5 Mei'), findsNothing);
    expect(find.text('Longsor Agam 5 Mei'), findsNothing);
    expect(find.text('Banjir Agam 5 Mei'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('news-clear-filters')));
    await tester.pumpAndSettle();
    expect(find.text('Banjir Agam 5 Mei'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Longsor Agam 5 Mei'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Longsor Agam 5 Mei'), findsOneWidget);
  });
}

NewsItem _filterItem(
  String id,
  String title,
  String category,
  String region,
  int day,
) => NewsItem(
  id: id,
  category: category,
  title: title,
  summary: 'Ringkasan $title',
  body: title,
  publishedAt: 'Contoh data',
  icon: Icons.newspaper,
  accent: Colors.orange,
  contentType: 'kejadian',
  region: region,
  eventAt: DateTime(2026, 5, day),
);

Finder _newsScrollable() => find.descendant(
  of: find.byKey(const PageStorageKey('news-list-scroll')),
  matching: find.byType(Scrollable),
);

/// Taps a category chip, scrolling the horizontal chip row until the chip is
/// built and visible (the row is lazy, so far chips do not exist yet).
Future<void> _tapCategory(WidgetTester tester, String label) async {
  final row = find.byKey(const ValueKey('news-category-filter'));
  final scrollable = find.descendant(
    of: row,
    matching: find.byType(Scrollable),
  );
  final chip = find.descendant(of: row, matching: find.text(label));
  // Chips are lazy and the row keeps its offset: reset left, then scroll right.
  final first = find.descendant(of: row, matching: find.text('Semua'));
  if (first.evaluate().isEmpty) {
    await tester.scrollUntilVisible(first, -120, scrollable: scrollable);
    await tester.pumpAndSettle();
  }
  if (chip.evaluate().isEmpty) {
    await tester.scrollUntilVisible(chip, 120, scrollable: scrollable);
  }
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}
