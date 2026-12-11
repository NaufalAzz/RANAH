import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'voice_recognition_failure.dart';
export 'voice_recognition_failure.dart';

abstract class VoiceEngine {
  Future<void> listen({
    required void Function(String words, bool isFinal) onText,
    required void Function(String message) onError,
    required void Function() onDone,
  });
  Future<void> cancel();
  Future<void> speak(String text);
  Future<void> stopSpeaking();
}

abstract interface class VoiceCaptureActivity {
  ValueListenable<bool> get captureActive;
}

abstract interface class VoiceCaptureLevel {
  ValueListenable<double?> get soundLevel;
}

abstract interface class VoiceRecognitionConfidence {
  ValueListenable<double?> get confidence;
}

abstract interface class VoiceRecognitionRecovery {
  VoiceRecognitionFailure? get recognitionFailure;
  bool get hasAndroidSettings;
  Future<void> openRecognitionSettings({bool permission = false});
}

abstract interface class VoiceRecognitionPreparation {
  ValueListenable<String?> get preparationNotice;
}

/// SpeechToText initializes once per process. Forward callbacks to the current
/// sheet so subsequent openings do not retain callbacks into disposed widgets.
class DeviceVoiceEngine
    implements
        VoiceEngine,
        VoiceCaptureActivity,
        VoiceCaptureLevel,
        VoiceRecognitionConfidence,
        VoiceRecognitionRecovery,
        VoiceRecognitionPreparation {
  DeviceVoiceEngine._() : _speech = SpeechToText();
  static final DeviceVoiceEngine _instance = DeviceVoiceEngine._();
  factory DeviceVoiceEngine() => _instance;

  @visibleForTesting
  DeviceVoiceEngine.forTesting(
    this._speech, {
    bool web = false,
    TargetPlatform platform = TargetPlatform.android,
    Duration operationTimeout = const Duration(seconds: 8),
    Duration localeTimeout = const Duration(seconds: 3),
  }) : _web = web,
       _platform = platform,
       _operationTimeout = operationTimeout,
       _localeTimeout = localeTimeout;

  final SpeechToText _speech;
  bool _web = kIsWeb;
  TargetPlatform _platform = defaultTargetPlatform;
  Duration _operationTimeout = const Duration(seconds: 8);
  Duration _localeTimeout = const Duration(seconds: 3);
  static const _support = MethodChannel('ranah/speech_support');
  Timer? _startupTimer;
  @override
  final ValueNotifier<String?> preparationNotice = ValueNotifier<String?>(null);
  @override
  VoiceRecognitionFailure? recognitionFailure;
  @override
  bool get hasAndroidSettings => !_web && _platform == TargetPlatform.android;

  void _diagnostic(String event) {
    if (kDebugMode) debugPrint('[RANAH/STT] $event');
  }

  void _failed(VoiceRecognitionFailure failure) {
    final report = _onError;
    _onText = null;
    _onError = null;
    _onDone = null;
    recognitionFailure = failure;
    _startupTimer?.cancel();
    captureActive.value = false;
    _diagnostic(
      'error=${failure.problem.name}; code=${failure.engineCode ?? 'local'}',
    );
    unawaited(
      _speech
          .cancel()
          .timeout(const Duration(seconds: 2))
          .catchError((Object _) {}),
    );
    report?.call(failure.message);
  }

  @override
  Future<void> openRecognitionSettings({bool permission = false}) async {
    if (!hasAndroidSettings) return;
    await _support.invokeMethod<void>(
      permission ? 'openAppSettings' : 'openVoiceSettings',
    );
  }

  @override
  final ValueNotifier<bool> captureActive = ValueNotifier<bool>(false);
  @override
  final ValueNotifier<double?> soundLevel = ValueNotifier<double?>(null);
  @override
  final ValueNotifier<double?> confidence = ValueNotifier<double?>(null);
  FlutterTts? _tts;
  int _ttsGeneration = 0;
  void Function(String, bool)? _onText;
  void Function(String)? _onError;
  void Function()? _onDone;

  @override
  Future<void> listen({
    required void Function(String, bool) onText,
    required void Function(String) onError,
    required void Function() onDone,
  }) async {
    _onText = onText;
    recognitionFailure = null;
    preparationNotice.value = null;
    captureActive.value = false;
    confidence.value = null;
    _onError = onError;
    _onDone = onDone;
    _diagnostic('initialize=start');
    bool available;
    try {
      available = await _speech
          .initialize(
            options: [SpeechToText.androidNoBluetooth],
            debugLogging: false,
            onError: (error) =>
                _failed(VoiceRecognitionFailure.fromCode(error.errorMsg)),
            onStatus: (status) {
              if (_onText == null) return;
              if (['listening', 'notListening', 'done'].contains(status)) {
                _diagnostic('status=$status');
              }
              if (status == 'listening') {
                _startupTimer?.cancel();
                captureActive.value = true;
              }
              if (status == 'notListening' || status == 'done') {
                captureActive.value = false;
              }
              if (status == 'done') {
                _startupTimer?.cancel();
                _onDone?.call();
              }
            },
          )
          .timeout(_operationTimeout);
    } on TimeoutException {
      if (_onText != onText) return;
      throw recognitionFailure = const VoiceRecognitionFailure(
        VoiceRecognitionProblem.timeout,
      );
    } catch (_) {
      if (_onText != onText) return;
      throw recognitionFailure = const VoiceRecognitionFailure(
        VoiceRecognitionProblem.initialization,
      );
    }
    // The sheet can be closed while the OS permission prompt is open.
    if (_onText != onText) return;
    _diagnostic('initialize=$available');
    if (!available) {
      var problem = VoiceRecognitionProblem.initialization;
      try {
        if (!await _speech.hasPermission.timeout(_operationTimeout)) {
          problem = VoiceRecognitionProblem.permission;
        } else if (hasAndroidSettings) {
          final status = await _support
              .invokeMapMethod<String, dynamic>('status')
              .timeout(_operationTimeout);
          if (status?['available'] == false)
            problem = VoiceRecognitionProblem.service;
        }
      } catch (_) {}
      if (_onText != onText) return;
      throw recognitionFailure = VoiceRecognitionFailure(problem);
    }
    // Language enumeration is advisory. Only the recognizer can reject an
    // explicit Indonesian request; never substitute the device's English default.
    var localeId = 'id-ID';
    if (!_web) {
      List<LocaleName> locales = [];
      try {
        locales = await _speech.locales().timeout(_localeTimeout);
      } on TimeoutException {
        if (_onText != onText) return;
        _diagnostic('locales=timeout; request=id-ID');
        preparationNotice.value =
            'Daftar bahasa tidak berhasil dimuat tepat waktu. Mencoba langsung dalam Bahasa Indonesia.';
      } catch (_) {
        if (_onText != onText) return;
        _diagnostic('locales=failed; request=id-ID');
        preparationNotice.value =
            'Daftar bahasa tidak berhasil dimuat. Mencoba langsung dalam Bahasa Indonesia.';
      }
      if (_onText != onText) return;
      final selected = selectIndonesianVoiceLocale(
        locales.map((locale) => locale.localeId),
      );
      localeId = selected ?? 'id-ID';
      if (selected == null && preparationNotice.value == null) {
        preparationNotice.value =
            'Daftar bahasa dari layanan kosong atau belum lengkap. Mencoba langsung dalam Bahasa Indonesia.';
      }
      final safeLocales = locales
          .map((locale) => locale.localeId)
          .where(
            (tag) =>
                RegExp(r'^[a-zA-Z]{2,3}([-_][a-zA-Z0-9]{2,8})*$').hasMatch(tag),
          )
          .take(200)
          .join(',');
      _diagnostic('locales=[$safeLocales]; selected=$localeId');
    }
    if (_onText != onText) return;
    _diagnostic('listen=requested');
    _startupTimer?.cancel();
    _startupTimer = Timer(_operationTimeout, () {
      if (_onText == onText && !captureActive.value) {
        _failed(const VoiceRecognitionFailure(VoiceRecognitionProblem.timeout));
      }
    });
    try {
      await _speech
          .listen(
            onSoundLevelChange: (level) {
              if (_onText == onText) soundLevel.value = level;
            },
            onResult: (result) {
              if (_onText != onText) return;
              _startupTimer?.cancel();
              _diagnostic('result=${result.finalResult ? 'final' : 'partial'}');
              confidence.value = result.confidence > 0
                  ? result.confidence
                  : null;
              _onText?.call(result.recognizedWords, result.finalResult);
            },
            listenOptions: SpeechListenOptions(
              localeId: localeId,
              onDevice: false,
              listenFor: const Duration(seconds: 30),
              pauseFor: const Duration(seconds: 4),
              cancelOnError: true,
              partialResults: true,
              listenMode: ListenMode.dictation,
            ),
          )
          .timeout(_operationTimeout);
    } on TimeoutException {
      if (_onText != onText) return;
      _startupTimer?.cancel();
      throw recognitionFailure = const VoiceRecognitionFailure(
        VoiceRecognitionProblem.timeout,
      );
    } catch (_) {
      if (_onText != onText) return;
      _startupTimer?.cancel();
      throw recognitionFailure =
          recognitionFailure ??
          const VoiceRecognitionFailure(VoiceRecognitionProblem.microphone);
    }
  }

  @override
  Future<void> cancel() async {
    _startupTimer?.cancel();
    _onText = null;
    _onError = null;
    _onDone = null;
    captureActive.value = false;
    soundLevel.value = null;
    await _speech.cancel().timeout(const Duration(seconds: 2));
  }

  @override
  Future<void> speak(String text) async {
    final generation = ++_ttsGeneration;
    final tts = _tts ??= FlutterTts();
    final available = await tts.isLanguageAvailable('id-ID');
    if (available != true && available != 1) {
      throw UnsupportedError('Suara Bahasa Indonesia belum tersedia.');
    }
    await tts.setLanguage('id-ID');
    await tts.setSpeechRate(0.45);
    await tts.awaitSpeakCompletion(true);
    if (generation != _ttsGeneration) return;
    await tts.speak(text);
  }

  @override
  Future<void> stopSpeaking() async {
    _ttsGeneration++;
    await _tts?.stop().timeout(const Duration(seconds: 2));
  }
}
