import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('dark progress interpolates independently of binary brightness', () {
    const light = RanahThemeTokens.light;
    const dark = RanahThemeTokens.dark;
    expect(light.lerp(dark, .25).darkProgress, .25);
    expect(dark.lerp(light, .25).darkProgress, .75);
  });

  testWidgets('header text size keeps the system scale', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => RanahTextSize(child: child!),
        home: const Scaffold(body: RanahTextSizeButton()),
      ),
    );
    final control = find.byKey(const ValueKey('text-size-control'));
    expect(tester.getSize(control), const Size.square(48));
    await tester.tap(control);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('text-size-preset-130')));
    await tester.pumpAndSettle();
    expect(
      MediaQuery.textScalerOf(tester.element(control)).scale(20),
      closeTo(20 * 1.4 * 1.3, .001),
    );
  });

  testWidgets(
    'RanahThemeController persists mode and RanahThemeToggle meets 48dp target',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final controller = RanahThemeController();
      await controller.load();
      expect(controller.mode, ThemeMode.dark);

      await tester.pumpWidget(
        AnimatedBuilder(
          animation: controller,
          builder: (context, _) => MaterialApp(
            themeMode: controller.mode,
            theme: ThemeData.light().copyWith(
              extensions: const [RanahThemeTokens.light],
            ),
            darkTheme: ThemeData.dark().copyWith(
              extensions: const [RanahThemeTokens.dark],
            ),
            themeAnimationDuration: Duration.zero,
            builder: (context, child) =>
                RanahThemeTransitionHost(controller: controller, child: child!),
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    Text(context.ranah.isDark ? 'dark' : 'light'),
                    RanahThemeToggle(controller: controller),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('dark'), findsOneWidget);
      final toggleSize = tester.getSize(find.byType(RanahThemeToggle));
      expect(toggleSize.width, greaterThanOrEqualTo(48));
      expect(toggleSize.height, greaterThanOrEqualTo(48));

      await tester.tap(find.byType(RanahThemeToggle));
      expect(controller.mode, ThemeMode.light);
      await tester.pumpAndSettle();

      expect(controller.mode, ThemeMode.light);
      expect(find.text('light'), findsOneWidget);

      final reloaded = RanahThemeController();
      await reloaded.load();
      expect(reloaded.mode, ThemeMode.light);
    },
  );
}
