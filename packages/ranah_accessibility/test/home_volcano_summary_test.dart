import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

void main() {
  testWidgets('volcano distribution bar fills its track proportionally', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark().copyWith(extensions: const [
          RanahThemeTokens.dark,
        ]),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              child: HomeVolcanoSummary(
                levels: [
                  ...List.filled(3, 3),
                  ...List.filled(24, 2),
                  ...List.filled(42, 1),
                ],
                total: 69,
                source: 'MAGMA Indonesia',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final segments = find.byType(ColoredBox).evaluate()
        .map((element) => (element.renderObject as RenderBox).size)
        .where((size) => size.width < 400)
        .toList();
    expect(segments, hasLength(3));
    for (final size in segments) {
      expect(size.height, 8);
    }
    expect(
      segments.map((size) => size.width.round()).toList(),
      [17, 139, 243],
    );
    expect(find.text('3 Siaga'), findsOneWidget);
    expect(find.text('42 Normal'), findsOneWidget);
  });
}
