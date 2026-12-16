import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

class _FakeVoice implements VoiceEngine {
  final spoken = <String>[];

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> stopSpeaking() async {}

  @override
  Future<void> cancel() async {}

  @override
  Future<void> listen({
    required void Function(String words, bool isFinal) onText,
    required void Function(String message) onError,
    required void Function() onDone,
  }) async {}
}

void main() {
  testWidgets('latihan hanya dimulai setelah konfirmasi dan dapat diulang', (
    tester,
  ) async {
    final voice = _FakeVoice();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showMarapiDrill(context, voice: voice),
              child: const Text('Latihan'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text).last);
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    await tap('Latihan');
    await tap('Batal');
    expect(find.text('Dimengerti'), findsNothing);
    expect(voice.spoken, isEmpty);
    await tap('Latihan');
    await tap('Mulai simulasi');
    expect(find.text(marapiSimulationBanner), findsWidgets);
    expect(find.text(marapiSimulationDisclaimer), findsWidgets);
    expect(voice.spoken, isEmpty);

    await tap('Dimengerti');
    expect(voice.spoken.single, startsWith('Simulasi. '));
    expect(find.text('Skema latihan • bukan peta jalan'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Simulasi. Penanda di dalam KRB contoh'),
      findsOneWidget,
    );
    for (var step = 1; step < MarapiSimulation.messages.length - 1; step++) {
      await tap('Langkah berikutnya');
    }
    expect(
      find.bySemanticsLabel('Simulasi. Penanda di batas KRB contoh'),
      findsOneWidget,
    );

    await tap('Langkah berikutnya');
    expect(
      find.bySemanticsLabel('Simulasi. Penanda di luar KRB contoh'),
      findsOneWidget,
    );
    expect(find.textContaining('Latihan selesai.'), findsOneWidget);
    expect(find.textContaining('bukan jalur'), findsOneWidget);
    expect(
      find.textContaining('masih bisa terpapar abu vulkanik'),
      findsOneWidget,
    );
    expect(voice.spoken.last, startsWith('Simulasi. Latihan selesai.'));
    expect(find.text('Langkah 5 dari 5'), findsOneWidget);

    await tap('Ulangi');
    expect(
      find.bySemanticsLabel('Simulasi. Penanda di dalam KRB contoh'),
      findsOneWidget,
    );
    expect(find.text('Langkah berikutnya'), findsOneWidget);
    expect(find.text('Sebelumnya'), findsNothing);
    await tap('Langkah berikutnya');
    await tap('Sebelumnya');
    expect(find.text('Langkah berikutnya'), findsOneWidget);
    expect(find.text('Langkah 1 dari 5'), findsOneWidget);

    await tap('Akhiri simulasi');
    await tap('Latihan');
    expect(find.text('Mulai simulasi'), findsOneWidget);
  });

  testWidgets('mode simulasi dapat dibuka dari lonceng dan dipulihkan', (
    tester,
  ) async {
    final controller = MarapiSimulation();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MarapiSimulationScope(
          controller: controller,
          child: MarapiSimulationLayer(
            controller: controller,
            child: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () =>
                      MarapiSimulationScope.maybeOf(context)?.start(),
                  child: const Text('Mulai'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();
    expect(find.text(marapiSimulationBanner), findsWidgets);

    await tester.tap(find.text('Dimengerti'));
    await tester.pumpAndSettle();
    expect(find.text('Langkah 1 dari 5'), findsOneWidget);
    expect(find.text('Akhiri simulasi'), findsOneWidget);

    await tester.tap(find.text('Buka peringatan'));
    await tester.pumpAndSettle();
    expect(find.text('Dimengerti'), findsOneWidget);
    await tester.tap(find.text('Dimengerti'));
    await tester.pumpAndSettle();
    expect(find.text('Langkah 1 dari 5'), findsOneWidget);

    await tester.tap(find.text('Akhiri simulasi'));
    await tester.pumpAndSettle();
    expect(find.text(marapiSimulationBanner), findsNothing);
    expect(find.text('Langkah 1 dari 5'), findsNothing);
    expect(controller.isActive, isFalse);
  });
}
