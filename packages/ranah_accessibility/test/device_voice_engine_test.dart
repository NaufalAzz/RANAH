import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';

class SpeechProbe extends Fake implements SpeechToText {
  List<LocaleName> languages = [LocaleName('id-ID', 'Indonesia')];
  bool available = true, permission = true, autoStart = true;
  bool failInit = false, failLocales = false, failListen = false;
  int starts = 0, queries = 0, cancels = 0;
  SpeechListenOptions? options;
  SpeechErrorListener? error;
  SpeechStatusListener? status;
  SpeechResultListener? result;
  Completer<bool>? initGate;
  Completer<List<LocaleName>>? localeGate;
  bool? debugLogging;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    switch (invocation.memberName) {
      case #initialize:
        error = invocation.namedArguments[#onError] as SpeechErrorListener?;
        status = invocation.namedArguments[#onStatus] as SpeechStatusListener?;
        debugLogging = invocation.namedArguments[#debugLogging] as bool?;
        if (failInit) return Future<bool>.error(StateError('fixture failure'));
        return initGate?.future ?? Future<bool>.value(available);
      case #hasPermission:
        return Future<bool>.value(permission);
      case #locales:
        queries++;
        if (failLocales)
          return Future<List<LocaleName>>.error(StateError('fixture failure'));
        return localeGate?.future ?? Future<List<LocaleName>>.value(languages);
      case #listen:
        starts++;
        options =
            invocation.namedArguments[#listenOptions] as SpeechListenOptions;
        result = invocation.namedArguments[#onResult] as SpeechResultListener?;
        if (failListen)
          return Future<void>.error(StateError('fixture failure'));
        if (autoStart) status?.call('listening');
        return Future<void>.value();
      case #cancel:
        cancels++;
        return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

class RecoveryProbe implements VoiceEngine, VoiceRecognitionRecovery {
  @override
  VoiceRecognitionFailure? recognitionFailure;
  @override
  bool get hasAndroidSettings => true;
  int starts = 0, settings = 0;
  bool? permissionSettings;
  bool settingsFail = false;
  @override
  Future<void> listen({
    required void Function(String, bool) onText,
    required void Function(String) onError,
    required void Function() onDone,
  }) async {
    starts++;
    throw recognitionFailure = const VoiceRecognitionFailure(
      VoiceRecognitionProblem.permission,
    );
  }

  @override
  Future<void> openRecognitionSettings({bool permission = false}) async {
    settings++;
    permissionSettings = permission;
    if (settingsFail) throw StateError('fixture failure');
  }

  @override
  Future<void> cancel() async {}
  @override
  Future<void> speak(String text) async {}
  @override
  Future<void> stopSpeaking() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SpeechProbe speech;
  late DeviceVoiceEngine engine;
  late List<String> failures;
  Future<void> start() =>
      engine.listen(onText: (_, _) {}, onError: failures.add, onDone: () {});
  setUp(() {
    speech = SpeechProbe();
    failures = [];
    engine = DeviceVoiceEngine.forTesting(speech);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('ranah/speech_support'), (
          call,
        ) async {
          if (call.method == 'status')
            return {'available': true, 'microphoneGranted': true};
          if (call.method == 'openAppSettings' ||
              call.method == 'openVoiceSettings')
            return null;
          throw StateError('Unexpected speech support action');
        });
  });
  tearDown(() async {
    await engine.cancel();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('ranah/speech_support'),
          null,
        );
  });

  for (final locale in [
    'id-ID',
    'id_ID',
    'id',
    'in-ID',
    'in_ID',
    'in',
    'ID-id',
    'IN_id',
    'id-Latn-ID',
  ]) {
    test('requests actual Indonesian engine locale $locale', () async {
      speech.languages = [
        LocaleName('en-US', 'English'),
        LocaleName(locale, 'Indonesia'),
      ];
      await start();
      expect(speech.options!.localeId, locale);
      expect(speech.options!.onDevice, isFalse);
      expect(speech.options!.cancelOnError, isTrue);
      expect(speech.debugLogging, isFalse);
      expect(engine.captureActive.value, isTrue);
    });
  }
  for (final locale in ['ind-ID', 'identity', 'en-ID', 'idX', 'id--ID']) {
    test('rejects non-Indonesian or malformed locale $locale', () {
      expect(selectIndonesianVoiceLocale([locale]), isNull);
    });
  }
  test(
    'prefers canonical Indonesia region while retaining exact engine tag',
    () {
      expect(selectIndonesianVoiceLocale(['id-MY', 'in_ID', 'ID_id']), 'ID_id');
    },
  );
  for (final listed in [
    <LocaleName>[],
    [LocaleName('en-US', 'English')],
  ]) {
    test(
      'advisory locale list ${listed.isEmpty ? 'empty' : 'incomplete'} tries explicit id-ID once',
      () async {
        speech.languages = listed;
        await start();
        expect(speech.starts, 1);
        expect(speech.options!.localeId, 'id-ID');
        expect(failures, isEmpty);
      },
    );
  }
  test(
    'locale enumeration failure still tries Indonesian without an English default',
    () async {
      speech.failLocales = true;
      await start();
      expect(speech.starts, 1);
      expect(speech.options!.localeId, 'id-ID');
    },
  );
  test('web requests id-ID without enumeration', () async {
    engine = DeviceVoiceEngine.forTesting(speech, web: true);
    await start();
    expect(speech.queries, 0);
    expect(speech.options!.localeId, 'id-ID');
    expect(engine.hasAndroidSettings, isFalse);
  });
  test(
    'initialization exception is not reported as unavailable language',
    () async {
      speech.failInit = true;
      await expectLater(
        start(),
        throwsA(
          isA<VoiceRecognitionFailure>().having(
            (e) => e.problem,
            'problem',
            VoiceRecognitionProblem.initialization,
          ),
        ),
      );
      expect(speech.starts, 0);
    },
  );
  test(
    'permission denied is distinct from initialization and language errors',
    () async {
      speech.available = false;
      speech.permission = false;
      await expectLater(
        start(),
        throwsA(
          isA<VoiceRecognitionFailure>().having(
            (e) => e.problem,
            'problem',
            VoiceRecognitionProblem.permission,
          ),
        ),
      );
      expect(speech.starts, 0);
    },
  );
  test(
    'missing Android recognition service is identified after initialization false',
    () async {
      speech.available = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('ranah/speech_support'),
            (_) async => {'available': false},
          );
      await expectLater(
        start(),
        throwsA(
          isA<VoiceRecognitionFailure>().having(
            (e) => e.problem,
            'problem',
            VoiceRecognitionProblem.service,
          ),
        ),
      );
    },
  );
  test(
    'initialization false with microphone permission and available service remains an initialization error',
    () async {
      speech.available = false;
      await expectLater(
        start(),
        throwsA(
          isA<VoiceRecognitionFailure>().having(
            (e) => e.problem,
            'problem',
            VoiceRecognitionProblem.initialization,
          ),
        ),
      );
    },
  );
  test(
    'listen exception stops startup timer and reports microphone failure',
    () async {
      speech.failListen = true;
      await expectLater(
        start(),
        throwsA(
          isA<VoiceRecognitionFailure>().having(
            (e) => e.problem,
            'problem',
            VoiceRecognitionProblem.microphone,
          ),
        ),
      );
    },
  );
  final errors = {
    'error_permission': VoiceRecognitionProblem.permission,
    'not-allowed': VoiceRecognitionProblem.permission,
    'error_language_not_supported': VoiceRecognitionProblem.languageUnsupported,
    'error_language_unavailable': VoiceRecognitionProblem.languageUnavailable,
    'error_network': VoiceRecognitionProblem.network,
    'error_network_timeout': VoiceRecognitionProblem.network,
    'error_audio_error': VoiceRecognitionProblem.microphone,
    'error_speech_timeout': VoiceRecognitionProblem.timeout,
    'error_no_match': VoiceRecognitionProblem.noMatch,
    'error_busy': VoiceRecognitionProblem.busy,
    'error_server_disconnected': VoiceRecognitionProblem.service,
    'unknown-sensitive-payload': VoiceRecognitionProblem.unknown,
  };
  for (final entry in errors.entries) {
    test(
      'engine code ${entry.key} has its own cause and does not retry a call',
      () async {
        await start();
        speech.error!(SpeechRecognitionError(entry.key, true));
        expect(engine.recognitionFailure!.problem, entry.value);
        expect(engine.captureActive.value, isFalse);
        expect(failures, [VoiceRecognitionFailure(entry.value).message]);
        expect(speech.starts, 1);
        expect(failures.single, isNot(contains('unknown-sensitive-payload')));
      },
    );
  }
  test(
    'retry after error creates one fresh Indonesian listening session',
    () async {
      await start();
      speech.error!(SpeechRecognitionError('error_network', true));
      await start();
      expect(speech.starts, 2);
      expect(engine.recognitionFailure, isNull);
      expect(speech.options!.localeId, 'id-ID');
    },
  );
  testWidgets('language enumeration timeout is advisory and uses id-ID', (
    tester,
  ) async {
    speech.localeGate = Completer<List<LocaleName>>();
    engine = DeviceVoiceEngine.forTesting(
      speech,
      localeTimeout: const Duration(milliseconds: 10),
    );
    final pending = start();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 11));
    await pending;
    expect(speech.options!.localeId, 'id-ID');
    speech.localeGate!.complete([]);
  });
  testWidgets(
    'initialization timeout is bounded and never starts recognition',
    (tester) async {
      speech.initGate = Completer<bool>();
      engine = DeviceVoiceEngine.forTesting(
        speech,
        operationTimeout: const Duration(milliseconds: 10),
      );
      final pending = expectLater(
        start(),
        throwsA(
          isA<VoiceRecognitionFailure>().having(
            (e) => e.problem,
            'problem',
            VoiceRecognitionProblem.timeout,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 11));
      await pending;
      expect(speech.starts, 0);
      speech.initGate!.complete(true);
    },
  );
  testWidgets('no listening signal reaches a bounded startup timeout', (
    tester,
  ) async {
    speech.autoStart = false;
    engine = DeviceVoiceEngine.forTesting(
      speech,
      operationTimeout: const Duration(milliseconds: 10),
    );
    await start();
    await tester.pump(const Duration(milliseconds: 11));
    expect(engine.recognitionFailure!.problem, VoiceRecognitionProblem.timeout);
    expect(failures, hasLength(1));
    expect(speech.cancels, greaterThan(0));
  });
  test(
    'cancellation during locale loading prevents a late microphone start',
    () async {
      speech.localeGate = Completer<List<LocaleName>>();
      final pending = start();
      await Future<void>.delayed(Duration.zero);
      await engine.cancel();
      speech.localeGate!.complete([LocaleName('id-ID', 'Indonesia')]);
      await pending;
      expect(speech.starts, 0);
      expect(failures, isEmpty);
    },
  );
  test(
    'debug diagnostics exclude transcripts, contact names, numbers and untrusted locale labels',
    () async {
      final lines = <String>[];
      final previous = debugPrint;
      debugPrint = (String? text, {int? wrapWidth}) {
        if (text != null) lines.add(text);
      };
      try {
        speech.languages = [
          LocaleName('id-ID', 'Nama Rahasia 081234567890'),
          LocaleName('081234567890', 'Nama Rahasia'),
        ];
        await start();
        speech.result!(
          SpeechRecognitionResult([
            SpeechRecognitionWords(
              'telepon Nama Rahasia 081234567890',
              null,
              0.9,
            ),
          ], 0),
        );
        speech.error!(
          SpeechRecognitionError('Nama Rahasia 081234567890', true),
        );
        expect(lines.join('\n'), contains('selected=id-ID'));
        expect(lines.join('\n'), isNot(contains('Nama Rahasia')));
        expect(lines.join('\n'), isNot(contains('081234567890')));
        expect(lines.join('\n'), isNot(contains('telepon')));
      } finally {
        debugPrint = previous;
      }
    },
  );

  for (final settingsFail in [false, true]) {
    testWidgets(
      'permission recovery ${settingsFail ? 'handles unavailable settings' : 'opens settings'} without starting another microphone session',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final recovery = RecoveryProbe()..settingsFail = settingsFail;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(body: VoiceNavigationSheet(engine: recovery)),
          ),
        );
        await tester.ensureVisible(find.byKey(const ValueKey('voice-start')));
        await tester.tap(find.byKey(const ValueKey('voice-start')));
        await tester.pumpAndSettle();
        expect(find.text('Coba lagi'), findsOneWidget);
        expect(find.textContaining('Izin mikrofon'), findsOneWidget);
        final settings = find.text('Buka pengaturan izin aplikasi');
        await tester.ensureVisible(settings);
        await tester.tap(settings);
        await tester.pumpAndSettle();
        expect(recovery.settings, 1);
        expect(recovery.permissionSettings, isTrue);
        expect(recovery.starts, 1);
        if (settingsFail)
          expect(
            find.textContaining('Pengaturan belum dapat dibuka'),
            findsOneWidget,
          );
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const ValueKey('voice-start')));
        await tester.tap(find.byKey(const ValueKey('voice-start')));
        await tester.pumpAndSettle();
        expect(recovery.starts, 2);
        expect(find.text('Coba lagi'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  }
}
