import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

void main() {
  testWidgets('field help has an accessible name and opens on tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RanahTooltip(message: 'Gunakan minimal 8 digit.'),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Gunakan minimal 8 digit.'), findsWidgets);
      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();
      expect(find.text('Gunakan minimal 8 digit.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('existing IconButton tooltips also respond to keyboard focus', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => RanahTooltipFocus(child: child!),
        home: Scaffold(
          body: IconButton(
            focusNode: focus,
            tooltip: 'Muat ulang data',
            onPressed: () {},
            icon: const Icon(Icons.refresh),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(find.text('Muat ulang data'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Muat ulang data'), findsNothing);
  });

  Widget app({FocusNode? focus, VoidCallback? onPressed}) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: RanahTooltip(
          message: 'Hapus foto dari laporan',
          child: IconButton(
            focusNode: focus,
            onPressed: onPressed ?? () {},
            icon: const Icon(Icons.close),
          ),
        ),
      ),
    ),
  );

  testWidgets('hover shows tooltip without intercepting the action', (
    tester,
  ) async {
    var clicks = 0;
    await tester.pumpWidget(app(onPressed: () => clicks++));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(IconButton)));
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    expect(find.text('Hapus foto dari laporan'), findsOneWidget);
    await tester.tap(find.byType(IconButton));
    expect(clicks, 1);
    await mouse.removePointer();
    await tester.pumpAndSettle();
  });

  testWidgets('keyboard focus shows tooltip and Escape dismisses it', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(app(focus: focus));
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(find.text('Hapus foto dari laporan'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Hapus foto dari laporan'), findsNothing);
  });

  testWidgets('long press shows tooltip on a narrow touch screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app());
    await tester.longPress(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(find.text('Hapus foto dari laporan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
