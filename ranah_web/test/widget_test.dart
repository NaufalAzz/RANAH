import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:ranah_web/main.dart';
import 'package:ranah_web/pages/emergency_contacts_page.dart';
import 'package:ranah_web/pages/home_page.dart';
import 'package:ranah_web/pages/admin_login_page.dart';
import 'package:ranah_web/pages/admin_panel_page.dart';
import 'package:ranah_web/theme/ranah_theme.dart';
import 'package:ranah_web/widgets/ranah_header.dart';

import 'support/reduce_motion.dart';

void main() {
  test(
    'shared text colors meet the 4.5:1 AA ratio on their tested surfaces',
    () {
      expect(
        _contrastRatio(RanahColors.muted, Colors.white),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(RanahColors.eruption, Colors.white),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(RanahColors.headerMuted, RanahColors.headerStart),
        greaterThanOrEqualTo(4.5),
      );
    },
  );

  testWidgets('font size setting scales text and navigation has 48dp targets', (
    tester,
  ) async {
    for (final size in [const Size(390, 844)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await _pumpReadyApp(tester);
      for (final destination in ['home', 'map', 'voice', 'news', 'menu']) {
        final nav = find.byKey(ValueKey('ranah-nav-$destination'));
        expect(tester.getSize(nav).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(nav).height, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);

      if (size.width == 390) {
        final label = find.text('Home').first;
        final originalHeight = tester.getSize(label).height;
        await tester.tap(find.byKey(const ValueKey('text-size-control')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('text-size-preset-130')));
        await tester.pumpAndSettle();
        expect(tester.getSize(label).height, greaterThan(originalHeight));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('Home header switches surface on scroll and restores at top', (
    tester,
  ) async {
    await _pumpReadyApp(tester);
    final header = find.byType(RanahHeader);
    expect(tester.widget<RanahHeader>(header).overlay, isTrue);
    final home = find.byType(Scrollable).first;
    await tester.drag(home, const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(tester.widget<RanahHeader>(header).overlay, isFalse);
    await tester.drag(home, const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(tester.widget<RanahHeader>(header).overlay, isTrue);
  });

  testWidgets('header navigation fits supported and collapsed widths', (
    tester,
  ) async {
    const fontsPath = 'packages/ranah_accessibility/assets/fonts';
    final fonts = FontLoader(ranahFontFamily)
      ..addFont(rootBundle.load('$fontsPath/PlusJakartaSans-Regular.ttf'))
      ..addFont(rootBundle.load('$fontsPath/PlusJakartaSans-Medium.ttf'))
      ..addFont(rootBundle.load('$fontsPath/PlusJakartaSans-SemiBold.ttf'));
    await fonts.load();
    const sizes = [
      Size(320, 720),
      Size(375, 800),
      Size(768, 800),
      Size(1280, 900),
      Size(1440, 900),
      // A transient collapsed viewport must not overflow.
      Size(1.6, 720),
    ];
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in sizes) {
      final collapsed = size.width < 2;
      tester.view.physicalSize = collapsed ? const Size(2, 900) : size;
      tester.view.devicePixelRatio = collapsed ? 1.25 : 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: RanahTheme.light,
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: const TextScaler.linear(1.3),
            ),
            child: Scaffold(
              body: Column(
                children: [
                  RanahHeader(
                    selected: RanahDestination.home,
                    onSelect: (_) {},
                    onNotifications: () {},
                  ),
                  const Expanded(child: SizedBox()),
                  if (size.width < 600)
                    RanahBottomNavigation(
                      selected: RanahDestination.home,
                      onSelect: (_) {},
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: 'viewport $size');
      if (!collapsed) {
        expect(
          tester
              .renderObject<RenderParagraph>(find.text('Suara'))
              .didExceedMaxLines,
          isFalse,
          reason: 'full voice label at 130% in viewport $size',
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('admin login validates required fields and never grants access', (
    tester,
  ) async {
    var previewOpened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: AdminLoginPage(
          onBack: () {},
          onPreview: () => previewOpened = true,
        ),
      ),
    );

    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Nama pengguna atau email wajib diisi.'), findsOneWidget);
    expect(find.text('Kata sandi wajib diisi.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('admin-username')),
      'contoh',
    );
    await tester.enterText(
      find.byKey(const ValueKey('admin-password')),
      'rahasia',
    );
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Layanan autentikasi belum terhubung. Tidak ada akses admin yang diberikan.',
      ),
      findsOneWidget,
    );
    expect(find.byType(AdminPanelPage), findsNothing);

    await tester.ensureVisible(find.text('Lihat pratinjau kerangka'));
    await tester.tap(find.text('Lihat pratinjau kerangka'));
    expect(previewOpened, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'admin preview navigation and server-unavailable state fit layouts',
    (tester) async {
      for (final size in [const Size(390, 844), const Size(1280, 900)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          MaterialApp(home: AdminPanelPage(onExit: () {})),
        );
        expect(
          find.textContaining('belum terhubung ke server.'),
          findsOneWidget,
        );
        expect(find.text('Data Gunung & Aktivitas'), findsWidgets);
        expect(tester.takeException(), isNull);

        if (size.width < 780) {
          await tester.tap(find.byKey(const ValueKey('admin-section-picker')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Pengaduan').last);
        } else {
          await tester.tap(find.text('Pengaduan').last);
        }
        await tester.pumpAndSettle();
        expect(
          find.text('Acuan kebutuhan ID tidak terbaca pada ekstrak BRD'),
          findsOneWidget,
        );
        expect(
          find.text('Peninjauan dan pengelolaan pengaduan'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  testWidgets(
    'activity page does not substitute local examples when API is unavailable',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpReadyApp(tester);
      await tester.tap(find.text('Peta').first);
      await tester.pumpAndSettle();
      expect(find.text('Peta dan Siaga Erupsi'), findsOneWidget);

      final activityAction = find.text('Laporan Aktivitas Gunung');
      await tester.ensureVisible(activityAction);
      await tester.tap(activityAction);
      await tester.pumpAndSettle();
      expect(find.text('Aktivitas Gunung Api'), findsOneWidget);

      expect(
        find.textContaining('Daftar gunung belum dapat dimuat'),
        findsOneWidget,
      );
      expect(find.text('Gunung Semeru'), findsNothing);
      expect(find.text('Gunung Marapi'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'news does not substitute local examples when API is unavailable',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pumpReadyApp(tester);
      await tester.tap(find.text('Berita').first);
      await tester.pumpAndSettle();
      expect(find.text('Berita Kebencanaan'), findsOneWidget);
      expect(find.textContaining('Berita belum dapat dimuat'), findsOneWidget);
      expect(find.textContaining('Contoh Berita:'), findsNothing);
      expect(find.textContaining('CONTOH'), findsNothing);
      expect(find.text('Coba lagi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('news error state fits a desktop viewport', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _pumpReadyApp(tester);
    await tester.tap(find.text('Berita').first);
    await tester.pumpAndSettle();
    expect(find.text('Berita Kebencanaan'), findsOneWidget);
    expect(find.textContaining('Berita belum dapat dimuat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('notifications require the Laravel feed and offer retry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpReadyApp(tester);
    await tester.tap(find.byTooltip('Info BMKG'));
    await tester.pumpAndSettle();

    expect(find.text('Info BMKG · Sumatera Barat'), findsOneWidget);
    expect(find.text('Info BMKG belum dapat dimuat.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.textContaining('DATA SIMULASI'), findsNothing);
    expect(find.byKey(const ValueKey('notification-card-0')), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Berita').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Info BMKG'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Berita Kebencanaan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('live notifications error state fits a desktop viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpReadyApp(tester);
    await tester.tap(find.byTooltip('Info BMKG'));
    await tester.pumpAndSettle();
    expect(find.text('Info BMKG belum dapat dimuat.'), findsOneWidget);
    expect(find.textContaining('DATA SIMULASI'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('live notifications do not expose sample destinations', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpReadyApp(tester);
    await tester.tap(find.byTooltip('Info BMKG'));
    await tester.pumpAndSettle();

    expect(find.text('Info BMKG belum dapat dimuat.'), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-card-0')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('emergency contacts open from Menu and call choices are safe', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpReadyApp(tester);
    await tester.tap(find.text('Menu').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kontak Darurat & Pengaduan'));
    await tester.pumpAndSettle();

    expect(find.text('Kontak & Pengaduan'), findsOneWidget);
    expect(find.text('Kontak Darurat'), findsNWidgets(2));
    expect(find.text('Pengaduan'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText().contains(
              'Untuk kondisi yang mengancam keselamatan jiwa',
            ),
      ),
      findsOneWidget,
    );
    for (final id in [
      'bnpb',
      'basarnas',
      'medical',
      'police',
      'fire',
      'integrated',
    ]) {
      expect(find.byKey(ValueKey('emergency-contact-$id')), findsOneWidget);
      expect(find.byKey(ValueKey('call-$id')), findsOneWidget);
    }
    expect(find.text('117'), findsOneWidget);
    final bnpbCall = find.byKey(const ValueKey('call-bnpb'));
    await tester.ensureVisible(bnpbCall);
    await tester.pumpAndSettle();
    await tester.tap(bnpbCall);
    await tester.pumpAndSettle();
    expect(find.text('Buka Telepon 117'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('115'), findsOneWidget);
    expect(find.text('118 / 119'), findsOneWidget);
    expect(find.text('110'), findsOneWidget);
    expect(find.text('113'), findsOneWidget);
    expect(find.text('112'), findsNWidgets(2));
    expect(
      find.byKey(const ValueKey('emergency-contact-padang-bpbd')),
      findsOneWidget,
    );
    expect(
      find.text('Ketersediaan layanan 112 bergantung pada wilayah.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    final medicalCard = find.byKey(const ValueKey('emergency-contact-medical'));
    for (final action in [
      find.byTooltip('Favoritkan Darurat Medis / Ambulans'),
      find.byTooltip('Salin nomor Darurat Medis / Ambulans'),
    ]) {
      expect(
        find.descendant(of: medicalCard, matching: action),
        findsOneWidget,
      );
      expect(tester.getSize(action).shortestSide, greaterThanOrEqualTo(48));
    }
    await tester.ensureVisible(find.byKey(const ValueKey('call-medical')));
    await tester.tap(find.byKey(const ValueKey('call-medical')));
    await tester.pumpAndSettle();
    expect(find.text('Pilih nomor layanan medis'), findsOneWidget);
    expect(find.text('118'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(BottomSheet), matching: find.text('119')),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: find.byType(BottomSheet), matching: find.text('119')),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.text('Hubungi Darurat Medis / Ambulans?'), findsOneWidget);
    expect(find.text('Buka Telepon 119'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Kontak Darurat & Pengaduan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('emergency contacts fit a desktop viewport', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpReadyApp(tester);
    await tester.tap(find.text('Menu').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kontak Darurat & Pengaduan'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('emergency-contact-integrated')),
      findsOneWidget,
    );
    final card = find.byKey(const ValueKey('emergency-contact-bnpb'));
    final copy = find.descendant(
      of: card,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is IconButton &&
            (widget.tooltip?.startsWith('Salin nomor ') ?? false),
      ),
    );
    expect(
      tester.getTopRight(card).dx - tester.getTopRight(copy).dx,
      lessThan(24),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'complaint tab validates fields and requires consent before submitting',
    (tester) async {
      for (final size in [const Size(390, 844), const Size(1280, 900)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: EmergencyContactsPage(onBack: () {})),
          ),
        );

        await tester.tap(find.text('Pengaduan').first);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('complaint-submit')), findsOneWidget);
        expect(find.text('Nama Pelapor'), findsOneWidget);
        expect(find.text('Email pelapor'), findsWidgets);
        expect(
          find.widgetWithText(TextFormField, 'Halaman atau fitur'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(TextFormField, 'Deskripsi masalah'),
          findsOneWidget,
        );
        expect(find.textContaining('Simulasi lokal'), findsNothing);

        final submit = find.byKey(const ValueKey('complaint-submit'));
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(find.textContaining('belum dikirim ke server'), findsNothing);
        expect(tester.takeException(), isNull);

        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'Pelapor Contoh');
        await tester.enterText(fields.at(1), 'pelapor@example.com');
        await tester.enterText(fields.at(2), '+62 812-3456-7890');
        await tester.enterText(fields.at(3), 'Padang, Sumatera Barat');
        await tester.enterText(
          fields.at(4),
          'Contoh Deskripsi masalah untuk simulasi.',
        );
        final category = find.byKey(const ValueKey('complaint-category'));
        await tester.ensureVisible(category);
        await tester.tap(category);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Masalah aplikasi').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(
          find.text('Persetujuan diperlukan sebelum mengirim.'),
          findsOneWidget,
        );
        expect(find.textContaining('diterima petugas'), findsNothing);
        expect(tester.takeException(), isNull);

        final contactsTab = find.text('Kontak Darurat').first;
        await tester.ensureVisible(contactsTab);
        await tester.tap(contactsTab);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('emergency-contact-bnpb')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  for (final width in [390.0, 1280.0]) {
    testWidgets(
      'all guide stages open from the menu and return at width $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await _pumpReadyApp(tester);
        await tester.tap(find.byKey(const ValueKey('ranah-nav-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Panduan Mitigasi'));
        await tester.pumpAndSettle();
        for (final lesson in mitigationLessons) {
          final category = find.byKey(ValueKey('guide-category-${lesson.id}'));
          await tester.ensureVisible(category);
          await tester.tap(category);
          await tester.pumpAndSettle();
          expect(find.text(lesson.steps.first.action), findsOneWidget);
          expect(
            find.text('Langkah 1 dari ${lesson.steps.length}'),
            findsOneWidget,
          );
          final back = find.byKey(const ValueKey('guide-back'));
          await tester.ensureVisible(back);
          await tester.tap(back);
          await tester.pumpAndSettle();
        }
        await tester.tap(find.byKey(const ValueKey('guide-back')));
        await tester.pumpAndSettle();
        expect(find.text('Panduan Mitigasi'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

Future<void> _pumpReadyApp(WidgetTester tester) async {
  reduceMotionForTest(tester);
  await tester.pumpWidget(const MyApp());
  await tester.pumpAndSettle();
}

double _contrastRatio(Color foreground, Color background) {
  double luminance(Color color) {
    double channel(double normalized) {
      return normalized <= .04045
          ? normalized / 12.92
          : math.pow((normalized + .055) / 1.055, 2.4).toDouble();
    }

    return .2126 * channel(color.r) +
        .7152 * channel(color.g) +
        .0722 * channel(color.b);
  }

  final light = luminance(foreground) > luminance(background)
      ? luminance(foreground)
      : luminance(background);
  final dark = luminance(foreground) > luminance(background)
      ? luminance(background)
      : luminance(foreground);
  return (light + .05) / (dark + .05);
}
