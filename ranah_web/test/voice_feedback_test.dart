import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:ranah_web/theme/ranah_theme.dart';
import 'package:ranah_web/main.dart';
import 'package:ranah_web/widgets/voice_navigation_hint.dart';

import 'support/reduce_motion.dart';

class ControlledVoiceEngine implements VoiceEngine, VoiceCaptureActivity {
  @override
  final ValueNotifier<bool> captureActive = ValueNotifier<bool>(false);
  Completer<void>? preparation;
  Completer<void>? speaking;
  int starts = 0;
  late void Function(String, bool) result;
  late void Function(String) error;
  late VoidCallback done;

  @override
  Future<void> listen({
    required void Function(String, bool) onText,
    required void Function(String) onError,
    required VoidCallback onDone,
  }) async {
    starts++;
    result = onText;
    error = onError;
    done = onDone;
    await preparation?.future;
    captureActive.value = true;
  }

  @override
  Future<void> cancel() async {}
  @override
  Future<void> stopSpeaking() async {}
  @override
  Future<void> speak(String text) async => await speaking?.future;
}

void main() {
  testWidgets('header text size control is blocked by the voice modal', (
    tester,
  ) async {
    reduceMotionForTest(tester);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final textSize = find.byKey(const ValueKey('text-size-control'));
    expect(textSize.hitTestable(), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ranah-nav-voice')));
    await tester.pumpAndSettle();
    expect(textSize.hitTestable(), findsNothing);
    expect(find.text('Mau buka fitur apa?'), findsOneWidget);
    await tester.tap(find.byTooltip('Tutup suara'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('text-size-control')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  Future<void> open(
    WidgetTester tester,
    ControlledVoiceEngine engine, {
    ValueChanged<VoiceDestination?>? selected,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: RanahTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                final destination = await showVoiceNavigation(
                  context,
                  engine: engine,
                  explainNavigation: true,
                );
                selected?.call(destination);
              },
              child: const Text('Buka suara'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka suara'));
    await tester.pumpAndSettle();
    expect(find.text('Mau buka fitur apa?'), findsOneWidget);
    expect(engine.starts, 0);
  }

  Future<void> start(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const ValueKey('voice-start')));
    await tester.tap(find.byKey(const ValueKey('voice-start')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'feedback follows preparation, partial speech and actual opening',
    (tester) async {
      final engine = ControlledVoiceEngine()
        ..preparation = Completer<void>()
        ..speaking = Completer<void>();
      VoiceDestination? destination;
      await open(tester, engine, selected: (value) => destination = value);
      await start(tester);
      expect(find.text('Menyiapkan mikrofon…'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('voice-start')))
            .onPressed,
        isNull,
      );
      engine.preparation!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Mendengarkan…'), findsOneWidget);
      engine.result('buka panduan', false);
      await tester.pumpAndSettle();
      expect(find.text('Mengenali ucapan…'), findsOneWidget);
      expect(destination, isNull);
      engine.captureActive.value = false;
      await tester.pumpAndSettle();
      expect(find.text('Mencari fitur…'), findsOneWidget);
      expect(
        tester.widget<VoiceMicrophone>(find.byType(VoiceMicrophone)).state,
        VoiceMicrophoneState.processing,
      );
      engine.result('buka panduan', true);
      await tester.pumpAndSettle();
      expect(find.text('Membuka fitur…'), findsOneWidget);
      expect(
        tester.widget<VoiceMicrophone>(find.byType(VoiceMicrophone)).state,
        VoiceMicrophoneState.found,
      );
      expect(destination, isNull);
      engine.speaking!.complete();
      await tester.pumpAndSettle();
      expect(destination, VoiceDestination.guide);
      expect(find.byKey(const ValueKey('voice-activity')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('errors and unrecognized results stop feedback and allow retry', (
    tester,
  ) async {
    final engine = ControlledVoiceEngine();
    await open(tester, engine);
    await start(tester);
    engine.error('Izin mikrofon ditolak');
    await tester.pumpAndSettle();
    expect(find.text('Izin mikrofon ditolak'), findsOneWidget);
    expect(
      tester.widget<VoiceMicrophone>(find.byType(VoiceMicrophone)).state,
      VoiceMicrophoneState.error,
    );
    expect(find.byKey(const ValueKey('voice-activity')), findsNothing);
    await start(tester);
    engine.result('mobil', true);
    await tester.pumpAndSettle();
    expect(find.textContaining('Perintah belum dikenali'), findsOneWidget);
    expect(
      tester.widget<VoiceMicrophone>(find.byType(VoiceMicrophone)).state,
      VoiceMicrophoneState.notFound,
    );
    expect(find.byKey(const ValueKey('voice-activity')), findsNothing);
    expect(engine.starts, 2);
  });

  testWidgets('ambiguous results show choices instead of continuing progress', (
    tester,
  ) async {
    final engine = ControlledVoiceEngine();
    await open(tester, engine);
    await start(tester);
    engine.result('gunung', true);
    await tester.pumpAndSettle();
    expect(find.text('4 fitur sesuai kata kunci'), findsOneWidget);
    expect(find.byKey(const ValueKey('voice-activity')), findsNothing);
    expect(find.byKey(const ValueKey('voice-result-map')), findsOneWidget);
  });

  testWidgets('stop ignores late speech and removes the activity indicator', (
    tester,
  ) async {
    final engine = ControlledVoiceEngine();
    await open(tester, engine);
    await start(tester);
    await tester.ensureVisible(find.text('Hentikan suara'));
    await tester.tap(find.text('Hentikan suara'));
    await tester.pumpAndSettle();
    engine.result('peta', true);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sesi dihentikan'), findsOneWidget);
    expect(find.byKey(const ValueKey('voice-activity')), findsNothing);
  });

  testWidgets(
    'session completion clears feedback without claiming a destination',
    (tester) async {
      final engine = ControlledVoiceEngine();
      await open(tester, engine);
      await start(tester);
      engine.done();
      await tester.pumpAndSettle();
      expect(find.textContaining('Sesi selesai'), findsOneWidget);
      expect(find.byKey(const ValueKey('voice-activity')), findsNothing);
    },
  );

  for (final tryVoice in [false, true]) {
    testWidgets(
      'hint saves dismissal and opens voice only on request: $tryVoice',
      (tester) async {
        var saved = false;
        var opened = 0;
        Widget app() => MaterialApp(
          home: Scaffold(
            body: VoiceNavigationHint(
              readDismissed: () => saved,
              saveDismissed: () => saved = true,
              onOpen: () => opened++,
            ),
          ),
        );
        await tester.pumpWidget(app());
        expect(opened, 0);
        await tester.tap(
          tryVoice
              ? find.byKey(const ValueKey('voice-hint-try'))
              : find.byTooltip('Tutup petunjuk Navigasi Suara'),
        );
        await tester.pumpAndSettle();
        expect(saved, isTrue);
        expect(opened, tryVoice ? 1 : 0);
        expect(
          find.byKey(const ValueKey('voice-navigation-hint')),
          findsNothing,
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(app());
        expect(
          find.byKey(const ValueKey('voice-navigation-hint')),
          findsNothing,
        );
      },
    );
  }
}
