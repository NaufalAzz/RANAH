import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'contact_repository_test.dart' show MemoryContactStorage, person;

class CommandEngine implements VoiceEngine {
  late void Function(String, bool) result;
  late void Function(String) error;
  late VoidCallback done;
  int starts = 0;
  bool recording = false, denied = false, hangCancel = false, hangStop = false;
  bool hangSpeak = false;
  final spoken = <String>[];
  @override
  Future<void> listen({
    required void Function(String, bool) onText,
    required void Function(String) onError,
    required VoidCallback onDone,
  }) async {
    result = onText;
    error = onError;
    done = onDone;
    starts++;
    if (denied) throw UnsupportedError('Izin mikrofon ditolak.');
    recording = true;
  }

  @override
  Future<void> cancel() {
    recording = false;
    return hangCancel ? Completer<void>().future : Future.value();
  }

  @override
  Future<void> stopSpeaking() =>
      hangStop ? Completer<void>().future : Future.value();
  @override
  Future<void> speak(String text) async {
    if (recording) throw StateError('TTS overlaps active STT');
    spoken.add(text);
    if (hangSpeak) await Completer<void>().future;
  }
}

class LowConfidenceEngine extends CommandEngine
    implements VoiceRecognitionConfidence {
  @override
  final confidence = ValueNotifier<double?>(.3);
}

void main() {
  late ContactRepository repository;
  late CommandEngine engine;
  late List<String> dialed;
  setUp(() {
    final storage = MemoryContactStorage();
    repository = ContactRepository(storage: storage, builtIns: () => []);
    storage.values[repository.storageKey] = jsonEncode({
      'contacts': [person().toJson()],
      'favorites': [],
    });
    engine = CommandEngine();
    dialed = [];
  });

  Future<void> open(
    WidgetTester tester, {
    Duration confirmation = const Duration(seconds: 30),
    Future<void> Function(String)? dialer,
    VoidCallback? onBack,
    Size size = const Size(800, 900),
    double scale = 1,
    DirectVoiceCall? directCalls,
  }) async {
    await repository.load();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.linear(scale),
          ),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => VoiceNavigationSheet(
                  engine: engine,
                  contacts: repository,
                  directCalls: directCalls,
                  explainNavigation: true,
                  dialer:
                      dialer ??
                      (number) async {
                        dialed.add(number);
                      },
                  onGoBack: onBack,
                  confirmationDuration: confirmation,
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('voice-start')));
    await tester.tap(find.byKey(const ValueKey('voice-start')));
    await tester.pumpAndSettle();
  }

  Future<void> say(
    WidgetTester tester,
    String text, {
    bool finalResult = true,
  }) async {
    engine.result(text, finalResult);
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.ensureVisible(find.byTooltip('Tutup suara'));
    await tester.tap(find.byTooltip('Tutup suara'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'alias lookup announces target then voice confirmation dispatches once',
    (tester) async {
      await open(tester);
      await say(tester, 'tolong telepon mama', finalResult: false);
      expect(find.byKey(const ValueKey('voice-call-target')), findsNothing);
      expect(dialed, isEmpty);
      await say(tester, 'tolong telepon mama');
      expect(find.textContaining('Konfirmasi tujuan: Ibu'), findsOneWidget);
      expect(engine.spoken, hasLength(1));
      expect(engine.spoken.single, contains('Ibu'));
      expect(
        engine.starts,
        2,
        reason: 'Listen for confirmation after TTS stops',
      );
      final stale = engine.result;
      await say(tester, 'ya telepon', finalResult: false);
      expect(dialed, isEmpty);
      await say(tester, 'ya telepon');
      stale('ya telepon', true);
      await tester.pumpAndSettle();
      expect(dialed, ['081234567890']);
      expect(
        find.textContaining('Permintaan membuka dialer dikirim'),
        findsOneWidget,
      );
      await close(tester);
    },
  );
  testWidgets(
    'voice cancellation removes pending call and invalidates confirmation callbacks',
    (tester) async {
      await open(tester);
      await say(tester, 'hubungi mama');
      final late = engine.result;
      await say(tester, 'batal');
      late('ya telepon', true);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('voice-call-target')), findsNothing);
      expect(dialed, isEmpty);
      await close(tester);
    },
  );
  testWidgets('confirmation expires and cannot be reused', (tester) async {
    await open(tester, confirmation: const Duration(seconds: 3));
    await say(tester, 'telepon ibu');
    final late = engine.result;
    await tester.pump(const Duration(seconds: 4));
    late('ya telepon', true);
    await tester.pumpAndSettle();
    expect(find.textContaining('Konfirmasi kedaluwarsa'), findsOneWidget);
    expect(dialed, isEmpty);
    await close(tester);
  });
  testWidgets(
    'closing the panel cancels pending target and ignores old callbacks',
    (tester) async {
      await open(tester);
      await say(tester, 'telepon ibu');
      final late = engine.result;
      await close(tester);
      late('ya telepon', true);
      await tester.pumpAndSettle();
      expect(dialed, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('same names require explicit target choice before confirmation', (
    tester,
  ) async {
    await repository.save(person(id: 'user-ibu-2', numbers: ['089999999999']));
    await open(tester);
    await say(tester, 'telepon ibu');
    expect(find.byKey(const ValueKey('voice-call-target')), findsNothing);
    expect(
      find.byKey(const ValueKey('voice-contact-user-ibu-081234567890')),
      findsOneWidget,
    );
    final choice = find.byKey(
      const ValueKey('voice-contact-user-ibu-2-089999999999'),
    );
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.pumpAndSettle();
    expect(find.textContaining('089999999999'), findsOneWidget);
    await say(tester, 'ya telepon');
    expect(dialed, ['089999999999']);
    await close(tester);
  });
  testWidgets(
    'missing contact and standalone confirmation cannot open dialer',
    (tester) async {
      await open(tester);
      await say(tester, 'telepon ayah');
      expect(find.textContaining('Kontak tidak ditemukan'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('voice-start')));
      await tester.tap(find.byKey(const ValueKey('voice-start')));
      await tester.pumpAndSettle();
      await say(tester, 'ya telepon');
      expect(find.textContaining('Tidak ada konfirmasi aktif'), findsOneWidget);
      expect(dialed, isEmpty);
      await close(tester);
    },
  );
  testWidgets('contact edits invalidate an already displayed confirmation', (
    tester,
  ) async {
    await open(tester);
    await say(tester, 'telepon ibu');
    await repository.save(person(numbers: ['089999999999']));
    await say(tester, 'ya telepon');
    expect(dialed, isEmpty);
    expect(find.textContaining('Tidak ada konfirmasi aktif'), findsOneWidget);
    await close(tester);
  });
  testWidgets('find contact lists results without preparing a call', (
    tester,
  ) async {
    await open(tester);
    await say(tester, 'cari kontak mama');
    expect(
      find.byKey(const ValueKey('voice-contact-user-ibu-081234567890')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('voice-call-target')), findsNothing);
    expect(dialed, isEmpty);
    await close(tester);
  });
  testWidgets('back exits existing panel and asks app to go back', (
    tester,
  ) async {
    var backs = 0;
    await open(tester, onBack: () => backs++);
    await say(tester, 'kembali');
    expect(backs, 1);
    expect(find.byType(VoiceNavigationSheet), findsNothing);
  });
  testWidgets('permission denial is recoverable without a phone action', (
    tester,
  ) async {
    engine.denied = true;
    await open(tester);
    expect(find.textContaining('Izin mikrofon ditolak'), findsOneWidget);
    expect(dialed, isEmpty);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('voice-start')))
          .onPressed,
      isNotNull,
    );
    await close(tester);
  });
  testWidgets(
    'manual confirmation remains available if confirmation STT fails',
    (tester) async {
      await open(tester);
      engine.denied = true;
      await say(tester, 'telepon ibu');
      expect(find.textContaining('Izin mikrofon ditolak'), findsOneWidget);
      expect(find.byKey(const ValueKey('voice-call-target')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('voice-confirm-call')),
      );
      await tester.tap(find.byKey(const ValueKey('voice-confirm-call')));
      await tester.pumpAndSettle();
      expect(dialed, ['081234567890']);
      await close(tester);
    },
  );
  testWidgets('low confidence requires repetition or manual selection', (
    tester,
  ) async {
    engine = LowConfidenceEngine();
    await open(tester);
    await say(tester, 'telepon ibu');
    expect(
      find.textContaining('Ucapan tujuan belum cukup jelas'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('voice-call-target')), findsNothing);
    expect(dialed, isEmpty);
    await close(tester);
  });
  testWidgets('timed out TTS is stopped before listening for confirmation', (
    tester,
  ) async {
    engine.hangSpeak = true;
    await open(tester);
    await say(tester, 'telepon ibu');
    expect(engine.starts, 1);
    expect(engine.recording, isFalse);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(engine.starts, 2);
    await say(tester, 'ya telepon');
    expect(dialed, ['081234567890']);
    await close(tester);
  });
  testWidgets(
    'manual confirmation stops active STT and cannot dispatch twice',
    (tester) async {
      await open(tester);
      await say(tester, 'telepon ibu');
      final button = find.byKey(const ValueKey('voice-confirm-call'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(engine.recording, isFalse);
      expect(dialed, ['081234567890']);
      engine.result('ya telepon', true);
      await tester.pumpAndSettle();
      expect(dialed, hasLength(1));
      await close(tester);
    },
  );
  testWidgets('dialer error displays the exact target and copy fallback', (
    tester,
  ) async {
    await open(tester, dialer: (_) async => throw StateError('unavailable'));
    await say(tester, 'telepon ibu');
    await say(tester, 'ya telepon');
    expect(find.text('Telepon belum dapat dibuka'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('081234567890'),
      ),
      findsOneWidget,
    );
    expect(find.text('Nomor tujuan: 081234567890'), findsOneWidget);
    expect(find.text('Salin nomor'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    await close(tester);
  });
  testWidgets('cancel and stop futures have finite waiting time', (
    tester,
  ) async {
    engine.hangCancel = true;
    engine.hangStop = true;
    await open(tester);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(engine.starts, 0);
    expect(
      find.textContaining('Sesi audio sebelumnya belum dapat dihentikan'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('voice-start')))
          .onPressed,
      isNotNull,
    );
    await close(tester);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
  });
  DirectVoiceCall direct(List<String> submitted) {
    const channel = MethodChannel('test/voice_direct');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'callStatus')
            return {
              'enabled': true,
              'supported': true,
              'permission': 'granted',
            };
          if (call.method == 'callDirect') {
            if (engine.recording)
              throw StateError(
                'Microphone remains active during call dispatch',
              );
            submitted.add((call.arguments as Map)['number'] as String);
            return 'submitted';
          }
          throw MissingPluginException();
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final calls = DirectVoiceCall(
      channel: channel,
      android: true,
      dialer: (n) async => dialed.add(n),
    );
    addTearDown(calls.dispose);
    return calls;
  }

  testWidgets(
    'final exact personal name directly calls the saved number once',
    (tester) async {
      final submitted = <String>[];
      await repository.save(person(name: 'Naufal'));
      await open(tester, directCalls: direct(submitted));
      final stale = engine.result;
      await say(tester, 'telpon naufal', finalResult: false);
      expect(submitted, isEmpty);
      await say(tester, 'telpon naufal');
      stale('telpon naufal', true);
      await tester.pumpAndSettle();
      expect(submitted, ['081234567890']);
      expect(dialed, isEmpty);
      expect(find.byKey(const ValueKey('voice-confirm-call')), findsNothing);
      await close(tester);
    },
  );

  testWidgets(
    'session ending with a partial call only offers a contact choice',
    (tester) async {
      final submitted = <String>[];
      await repository.save(person(name: 'Davi'));
      await open(tester, directCalls: direct(submitted));
      await say(tester, 'telepon Davi', finalResult: false);
      engine.done();
      await tester.pumpAndSettle();
      expect(find.text('Pilih 081234567890'), findsOneWidget);
      expect(find.byKey(const ValueKey('voice-confirm-call')), findsNothing);
      expect(submitted, isEmpty);
      expect(dialed, isEmpty);
      await close(tester);
    },
  );

  for (final manual in [false, true]) {
    testWidgets(
      'direct confirmation by ${manual ? 'button' : 'voice'} submits once and ignores stale callback',
      (tester) async {
        final submitted = <String>[];
        await repository.save(person(name: 'Ibu Kandung'));
        await open(tester, directCalls: direct(submitted));
        await say(tester, 'telepon ibu', finalResult: false);
        expect(submitted, isEmpty);
        await say(tester, 'telepon ibu');
        expect(engine.spoken.single, contains('081234567890'));
        expect(engine.spoken.single, contains('panggilan langsung'));
        expect(find.text('Telepon sekarang'), findsOneWidget);
        final stale = engine.result;
        if (manual) {
          final button = find.byKey(const ValueKey('voice-confirm-call'));
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
        } else {
          await say(tester, 'ya telepon', finalResult: false);
          expect(submitted, isEmpty);
          await say(tester, 'ya telepon');
        }
        stale('ya telepon', true);
        await tester.pumpAndSettle();
        expect(
          submitted,
          ['081234567890'],
          reason: tester
              .widgetList<Text>(find.byType(Text))
              .map((t) => t.data)
              .join(' | '),
        );
        expect(dialed, isEmpty);
        expect(
          find.textContaining('Status tersambung belum diketahui'),
          findsOneWidget,
          reason: tester
              .widgetList<Text>(find.byType(Text))
              .map((t) => t.data)
              .join(' | '),
        );
        await close(tester);
      },
    );
  }
  for (final scenario in [
    'batal',
    'jangan telepon ibu',
    'expired',
    'closed',
    'changed',
    'ambiguous',
    'session ended',
  ]) {
    testWidgets('direct mode rejects $scenario and stale confirmation', (
      tester,
    ) async {
      final submitted = <String>[];
      await repository.save(person(name: 'Ibu Kandung'));
      if (scenario == 'ambiguous')
        await repository.save(person(id: 'user-ibu-2', name: 'Ibu Mertua'));
      await open(tester, directCalls: direct(submitted));
      await say(tester, 'telepon ibu');
      final stale = engine.result;
      switch (scenario) {
        case 'expired':
          await tester.pump(const Duration(seconds: 31));
          await tester.pumpAndSettle();
        case 'closed':
          await close(tester);
        case 'changed':
          await repository.save(person(category: ContactCategory.regional));
          await say(tester, 'ya telepon');
        case 'ambiguous':
          expect(find.byKey(const ValueKey('voice-call-target')), findsNothing);
        case 'session ended':
          engine.done();
          await tester.pumpAndSettle();
        default:
          await say(tester, scenario);
      }
      stale('ya telepon', true);
      await tester.pumpAndSettle();
      expect(submitted, isEmpty);
      expect(dialed, isEmpty);
      if (scenario != 'closed') await close(tester);
    });
  }
  testWidgets('direct confirmation aborts when microphone cannot stop', (
    tester,
  ) async {
    final submitted = <String>[];
    await repository.save(person(name: 'Ibu Kandung'));
    await open(tester, directCalls: direct(submitted));
    await say(tester, 'telepon ibu');
    engine.hangCancel = true;
    await say(tester, 'ya telepon');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(submitted, isEmpty);
    expect(dialed, isEmpty);
    expect(find.textContaining('Audio belum berhenti'), findsOneWidget);
    engine.hangCancel = false;
    await close(tester);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('confirmation remains reachable at 320px with 200 percent text', (
    tester,
  ) async {
    await open(tester, size: const Size(320, 740), scale: 2);
    await say(tester, 'telepon ibu');
    await tester.ensureVisible(
      find.byKey(const ValueKey('voice-confirm-call')),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('voice-call-target')), findsOneWidget);
    await close(tester);
  });
}
