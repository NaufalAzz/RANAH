import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

void main() {
  Widget app(VoiceMicrophoneState state, {bool reduceMotion = false}) =>
      MaterialApp(
        theme: ThemeData.light(),
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: Center(child: VoiceMicrophone(state: state)),
        ),
      );

  testWidgets('waves animate during capture and stop when processing starts', (
    tester,
  ) async {
    await tester.pumpWidget(app(VoiceMicrophoneState.listening));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('voice-ripples')), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(app(VoiceMicrophoneState.processing));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('voice-ripples')), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.mic_rounded)).color,
      RanahThemeTokens.light.accentWarm,
    );
  });

  testWidgets('success and failure use different colors and result symbols', (
    tester,
  ) async {
    await tester.pumpWidget(app(VoiceMicrophoneState.found));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.mic_rounded)).color,
      RanahThemeTokens.light.safeText,
    );
    expect(find.byKey(const ValueKey('voice-ripples')), findsNothing);
    await tester.pumpWidget(app(VoiceMicrophoneState.notFound));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.question_mark_rounded), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.mic_rounded)).color,
      RanahThemeTokens.light.eruptionText,
    );
    expect(find.byKey(const ValueKey('voice-ripples')), findsNothing);
  });

  testWidgets('reduced motion stops waves while retaining listening status', (
    tester,
  ) async {
    await tester.pumpWidget(app(VoiceMicrophoneState.listening));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('voice-ripples')), findsOneWidget);
    await tester.pumpWidget(
      app(VoiceMicrophoneState.listening, reduceMotion: true),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('voice-ripples')), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.mic_rounded)).color,
      RanahThemeTokens.light.accent,
    );
  });
}
