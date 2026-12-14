import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_web/main.dart';
import 'package:ranah_web/widgets/ranah_header.dart';

import 'support/reduce_motion.dart';

void main() {
  testWidgets('a collapsed browser surface preserves the last usable layout', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    reduceMotionForTest(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(RanahHeader)), const Size(1440, 64));
    expect(tester.takeException(), isNull);

    tester.view.devicePixelRatio = 1.2;
    for (final physicalSize in const [
      Size(2, 2),
      Size.zero,
      Size(40, 40),
      Size(1440, 2),
      Size(2, 900),
    ]) {
      tester.view.physicalSize = physicalSize;
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '$physicalSize');
      expect(tester.getSize(find.byType(RanahHeader)), const Size(1440, 64));
    }

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(768, 1024);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(RanahHeader)), const Size(768, 64));
    await tester.tap(find.byKey(const ValueKey('ranah-nav-news')));
    await tester.pumpAndSettle();
    expect(find.text('Cari berita'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'collapsed startup uses the display until viewport metrics arrive',
    (tester) async {
      tester.view.display.devicePixelRatio = 1.2;
      tester.view.display.size = const Size(1728, 1080);
      tester.view.devicePixelRatio = 1.2;
      tester.view.physicalSize = const Size(2, 2);
      addTearDown(tester.view.display.resetDevicePixelRatio);
      addTearDown(tester.view.display.resetSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      reduceMotionForTest(tester);
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(RanahHeader)), const Size(1440, 64));
      expect(tester.takeException(), isNull);

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(RanahHeader)), const Size(1366, 64));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('startup waits when both viewport and display are collapsed', (
    tester,
  ) async {
    tester.view.display.devicePixelRatio = 1.2;
    tester.view.display.size = const Size(2, 2);
    tester.view.devicePixelRatio = 1.2;
    tester.view.physicalSize = const Size(2, 2);
    addTearDown(tester.view.display.resetDevicePixelRatio);
    addTearDown(tester.view.display.resetSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    reduceMotionForTest(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(RanahHeader), findsNothing);

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1366, 768);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(RanahHeader)), const Size(1366, 64));
    expect(tester.takeException(), isNull);
  });

  for (final viewport in const [
    Size(1440, 900),
    Size(1366, 768),
    Size(1280, 720),
    Size(1024, 768),
    Size(768, 1024),
  ]) {
    testWidgets('normal viewport $viewport keeps its actual layout size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = viewport;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      reduceMotionForTest(tester);
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(Scaffold)), viewport);
      expect(
        tester.getSize(find.byType(RanahHeader)),
        Size(viewport.width, 64),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
