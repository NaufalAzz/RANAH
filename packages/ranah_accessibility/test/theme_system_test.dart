import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('RanahThemeController persists mode and RanahThemeToggle meets 48dp target', (
    tester,
  ) async {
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
    await tester.pumpAndSettle();

    expect(controller.mode, ThemeMode.light);
    expect(find.text('light'), findsOneWidget);

    final reloaded = RanahThemeController();
    await reloaded.load();
    expect(reloaded.mode, ThemeMode.light);
  });
}
