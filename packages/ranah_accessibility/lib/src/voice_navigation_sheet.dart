import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'ranah_theme_system.dart';
import 'voice_command.dart';
import 'voice_engine.dart';
import 'voice_microphone.dart';
import 'contact_repository.dart';
import 'phone_actions.dart';
import 'voice_call_request.dart';
import 'direct_voice_call.dart';

Future<VoiceDestination?> showVoiceNavigation(
  BuildContext context, {
  VoiceEngine? engine,
  bool explainNavigation = false,
  ContactRepository? contacts,
  Future<void> Function(String)? dialer,
  DirectVoiceCall? directCalls,
  VoidCallback? onGoBack,
}) {
  final tokens = context.ranah;
  final barrierColor = tokens.blendColor(
    const Color(0x591B241F),
    const Color(0xAA030919),
  );
  final animationStyle = MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : null;

  Widget content(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      textTheme: Theme.of(context).textTheme.apply(
        bodyColor: Theme.of(context).colorScheme.onSurface,
        displayColor: Theme.of(context).colorScheme.onSurface,
      ),
    ),
    child: VoiceNavigationSheet(
      engine: engine ?? DeviceVoiceEngine(),
      explainNavigation: explainNavigation,
      contacts: contacts,
      dialer: dialer,
      directCalls: directCalls,
      onGoBack: onGoBack,
    ),
  );

  if (MediaQuery.sizeOf(context).width >= 760) {
    return showDialog<VoiceDestination>(
      context: context,
      useRootNavigator: false,
      barrierColor: barrierColor,
      animationStyle: animationStyle,
      builder: (context) => Dialog(
        backgroundColor: tokens.pageBg,
        constraints: const BoxConstraints(maxWidth: 560),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: content(context),
      ),
    );
  }

  return showModalBottomSheet<VoiceDestination>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: tokens.pageBg,
    barrierColor: barrierColor,
    sheetAnimationStyle: animationStyle,
    constraints: const BoxConstraints(maxWidth: 600),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (context) => SafeArea(top: false, child: content(context)),
  );
}

class VoiceNavigationSheet extends StatefulWidget {
  const VoiceNavigationSheet({
    required this.engine,
    this.explainNavigation = false,
    this.contacts,
    this.dialer,
    this.directCalls,
    this.onGoBack,
    this.confirmationDuration = const Duration(seconds: 30),
    super.key,
  });
  final VoiceEngine engine;
  final bool explainNavigation;
  final ContactRepository? contacts;
  final Future<void> Function(String)? dialer;
  final DirectVoiceCall? directCalls;
  final VoidCallback? onGoBack;
  final Duration confirmationDuration;

  @override
  State<VoiceNavigationSheet> createState() => _VoiceNavigationSheetState();
}

class _VoiceNavigationSheetState extends State<VoiceNavigationSheet>
    with WidgetsBindingObserver {
  bool _busy = false;
  bool _listening = false;
  bool _opening = false;
  bool _captureStarted = false;
  VoiceMicrophoneState _outcome = VoiceMicrophoneState.idle;
  String _words = '';

  /// Set when the last session already processed a final transcript, so a
  /// trailing `done` status must not overwrite the navigation.
  bool _finalHandled = false;
  String _message = 'Tekan mikrofon, lalu sebutkan fitur yang ingin dicari.';
  List<VoiceDestination> _choices = [];
  int _session = 0;
  Timer? _timeout;
  Timer? _confirmationTimer;
  VoiceCallRequest? _pendingCall;
  List<RanahContact> _contactChoices = [];
  bool _choosingCall = false;
  bool _dialing = false;
  bool _searchingContacts = false;
  String _lastDialNumber = '';
  bool _wasRestricted = false;
  int _privacyRevision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _capture?.addListener(_captureChanged);
    _preparation?.addListener(_preparationChanged);
    _wasRestricted = widget.contacts?.restricted ?? false;
    _privacyRevision = widget.contacts?.privacyRevision ?? 0;
    widget.contacts?.addListener(_contactsChanged);
    unawaited(_refreshCalls());
  }

  void _contactsChanged() {
    final restricted = widget.contacts?.restricted ?? false;
    final revision = widget.contacts?.privacyRevision ?? 0;
    final changed =
        (restricted && !_wasRestricted) || revision != _privacyRevision;
    _wasRestricted = restricted;
    _privacyRevision = revision;
    if (changed) {
      if (restricted) {
        _privacyChanged();
      } else if (mounted) {
        _cancel();
        setState(() {
          _words = '';
          _message = 'Kontak tambahan lokal telah diperbarui. Mulai sesi baru.';
        });
      }
    }
  }

  void _privacyChanged() {
    if (!mounted || widget.contacts?.restricted != true) return;
    _cancel();
    setState(() {
      _words = '';
      _message =
          'Kontak tambahan terkunci. Buka perlindungan kontak terlebih dahulu. Kontak resmi tetap tersedia.';
    });
  }

  Future<void> _refreshCalls() async {
    try {
      await widget.directCalls?.refresh();
    } catch (_) {}
  }

  ValueListenable<bool>? get _capture => widget.engine is VoiceCaptureActivity
      ? (widget.engine as VoiceCaptureActivity).captureActive
      : null;

  VoiceRecognitionRecovery? get _recovery =>
      widget.engine is VoiceRecognitionRecovery
      ? widget.engine as VoiceRecognitionRecovery
      : null;

  ValueListenable<String?>? get _preparation =>
      widget.engine is VoiceRecognitionPreparation
      ? (widget.engine as VoiceRecognitionPreparation).preparationNotice
      : null;

  void _preparationChanged() {
    final notice = _preparation?.value;
    if (!mounted || !_busy || _captureStarted || _opening || notice == null)
      return;
    setState(() => _message = notice);
  }

  Future<void> _openRecognitionSettings() async {
    final recovery = _recovery;
    if (recovery == null) return;
    final permission =
        recovery.recognitionFailure?.problem ==
        VoiceRecognitionProblem.permission;
    _cancel();
    try {
      await recovery
          .openRecognitionSettings(permission: permission)
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      if (mounted)
        setState(() {
          _outcome = VoiceMicrophoneState.error;
          _message =
              'Pengaturan belum dapat dibuka. Buka Pengaturan Android secara manual untuk memeriksa izin atau layanan suara.';
        });
    }
  }

  void _captureChanged() {
    if (!mounted || !_busy || _opening) return;
    final active = _capture!.value;
    if (!active && !_captureStarted) return;
    setState(() {
      _listening = active;
      _captureStarted = _captureStarted || active;
      _message = active
          ? 'Sedang mendengarkan. Silakan sebutkan nama fitur.'
          : 'Ucapan diterima. Sedang mencari fitur yang sesuai.';
    });
  }

  VoiceMicrophoneState get _micState => _opening
      ? VoiceMicrophoneState.found
      : _busy
      ? (_listening
            ? VoiceMicrophoneState.listening
            : VoiceMicrophoneState.processing)
      : _outcome;

  Future<bool> _silence() async {
    var quiet = true;
    try {
      await widget.engine.cancel().timeout(const Duration(seconds: 2));
    } catch (_) {
      quiet = false;
    }
    try {
      await widget.engine.stopSpeaking().timeout(const Duration(seconds: 2));
    } catch (_) {
      quiet = false;
    }
    return quiet;
  }

  void _cancel({bool preservePending = false}) {
    if (!preservePending) _clearPendingCall();
    _session++;
    _timeout?.cancel();
    unawaited(_silence());
    if (mounted)
      setState(() {
        _busy = false;
        _listening = false;
        _opening = false;
        _dialing = false;
        _searchingContacts = false;
        _captureStarted = false;
        _outcome = VoiceMicrophoneState.idle;
        _choices = [];
        _contactChoices = [];
        _lastDialNumber = '';
        _message = 'Sesi dihentikan. Tekan mikrofon untuk mencoba lagi.';
      });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached ||
        (state == AppLifecycleState.inactive && _listening))
      _cancel();
  }

  @override
  void dispose() {
    widget.contacts?.removeListener(_contactsChanged);
    _clearPendingCall();
    WidgetsBinding.instance.removeObserver(this);
    _capture?.removeListener(_captureChanged);
    _preparation?.removeListener(_preparationChanged);
    _session++;
    _timeout?.cancel();
    unawaited(_silence());
    super.dispose();
  }

  Future<void> _listen() async {
    if (_busy) return;
    final session = ++_session;
    setState(() {
      _busy = true;
      _captureStarted = false;
      _outcome = VoiceMicrophoneState.idle;
      _words = '';
      _lastDialNumber = '';
      _choices = [];
      _finalHandled = false;
      _message = 'Menyiapkan mikrofon. Izinkan akses jika diminta perangkat.';
    });
    final quiet = await _silence();
    if (!mounted || session != _session) return;
    if (!quiet) {
      setState(() {
        _busy = false;
        _listening = false;
        _outcome = VoiceMicrophoneState.error;
        _message =
            'Sesi audio sebelumnya belum dapat dihentikan. Coba lagi atau gunakan tombol manual.';
      });
      return;
    }
    _timeout = Timer(const Duration(seconds: 40), () {
      if (mounted && session == _session && !_opening) {
        _cancel();
        setState(() {
          _outcome = VoiceMicrophoneState.error;
          _message = const VoiceRecognitionFailure(
            VoiceRecognitionProblem.timeout,
          ).message;
        });
      }
    });
    try {
      await widget.engine.listen(
        onText: (words, isFinal) {
          if (!mounted || session != _session || _opening) return;
          setState(
            () => _words = widget.contacts?.restricted == true ? '' : words,
          );
          if (isFinal) {
            _timeout?.cancel();
            _session++;
            _finalHandled = true;
            setState(() {
              _busy = false;
              _listening = false;
            });
            unawaited(_processIntent(resolveVoiceIntent(words)));
          }
        },
        onError: (message) {
          if (!mounted || session != _session || _opening) return;
          _cancel(preservePending: _pendingCall != null);
          setState(() {
            _outcome = VoiceMicrophoneState.error;
            _message = message;
          });
        },
        onDone: () {
          if (!mounted || session != _session || _opening) return;
          final intent = resolveVoiceIntent(_words);
          final canReviewContact =
              _pendingCall == null &&
              intent.type == VoiceIntentType.callContact;
          // Some Android recognisers end the session without ever reporting a
          // final result; the last transcript must still navigate.
          final recovered =
              !_finalHandled &&
              const {
                VoiceIntentType.navigate,
                VoiceIntentType.showContacts,
                VoiceIntentType.goBack,
              }.contains(intent.type);
          _clearPendingCall();
          _session++;
          _timeout?.cancel();
          if (!canReviewContact) unawaited(_silence());
          setState(() {
            _listening = false;
            _busy = false;
            if (!recovered) {
              _outcome = VoiceMicrophoneState.notFound;
              _message = 'Sesi selesai. Tekan mikrofon untuk mencoba lagi.';
            }
          });
          if (recovered) {
            unawaited(_processIntent(intent));
          } else if (canReviewContact) {
            // A partial transcript can suggest a contact, but cannot place a call.
            unawaited(_processIntent(intent, isFinal: false));
          }
        },
      );
      if (!mounted || session != _session || !_busy || _opening) return;
      setState(() {
        _listening = _capture?.value ?? true;
        _captureStarted = _captureStarted || _listening;
        _message = _listening
            ? 'Sedang mendengarkan. Silakan sebutkan nama fitur.'
            : _preparation?.value ??
                  'Menunggu layanan pengenalan suara. Mikrofon belum aktif.';
      });
    } catch (error) {
      if (!mounted || session != _session) return;
      _cancel(preservePending: _pendingCall != null);
      setState(() {
        _outcome = VoiceMicrophoneState.error;
        _message = error is VoiceRecognitionFailure
            ? error.message
            : error is UnsupportedError
            ? error.message ?? 'Pengenalan suara tidak tersedia.'
            : 'Mikrofon belum dapat digunakan. Periksa izin dan koneksi, atau kembali ke navigasi aplikasi.';
      });
    }
  }

  void _clearPendingCall() {
    _confirmationTimer?.cancel();
    _pendingCall?.cancel();
    _pendingCall = null;
  }

  Future<void> _processIntent(VoiceIntent intent, {bool isFinal = true}) async {
    if (intent.type == VoiceIntentType.cancelCall) {
      _cancel();
      return;
    }
    if (intent.type == VoiceIntentType.confirmCall) {
      await _confirmCall();
      return;
    }
    _clearPendingCall();
    setState(() => _contactChoices = []);
    if (intent.type == VoiceIntentType.goBack) {
      final session = ++_session;
      await _silence();
      if (!mounted || session != _session) return;
      Navigator.pop(context);
      widget.onGoBack?.call();
      return;
    }
    if ([
          VoiceIntentType.callContact,
          VoiceIntentType.callEmergency,
          VoiceIntentType.findContact,
        ].contains(intent.type) &&
        widget.contacts != null) {
      final confidence = widget.engine is VoiceRecognitionConfidence
          ? (widget.engine as VoiceRecognitionConfidence).confidence.value
          : null;
      if (isFinal && confidence != null && confidence < .5) {
        unawaited(_silence());
        setState(
          () => _message =
              'Ucapan tujuan belum cukup jelas. Sebutkan kembali nama kontak atau pilih secara manual.',
        );
        return;
      }
      final session = ++_session;
      setState(() {
        _busy = true;
        _searchingContacts = true;
        _message = 'Mencari kontak yang sesuai…';
      });
      await _silence();
      try {
        await widget.contacts!.load().timeout(const Duration(seconds: 5));
      } catch (_) {
        if (mounted && session == _session) _cancel();
        return;
      }
      if (!mounted || session != _session) return;
      final restricted = widget.contacts!.restricted;
      final matches = widget.contacts!
          .search(intent.query)
          .where(
            (c) =>
                (intent.type != VoiceIntentType.callEmergency ||
                    c.category != ContactCategory.personal) &&
                (!c.builtIn || c.verified),
          )
          .toList();
      _choosingCall = intent.type != VoiceIntentType.findContact;
      setState(() {
        if (restricted) _words = '';
        _busy = false;
        _searchingContacts = false;
        _contactChoices = matches;
        _outcome = matches.isEmpty
            ? VoiceMicrophoneState.notFound
            : VoiceMicrophoneState.choices;
        _message = matches.isEmpty
            ? (restricted
                  ? 'Kontak tambahan terkunci. Buka perlindungan kontak terlebih dahulu. Kontak resmi tetap tersedia.'
                  : widget.contacts!.error ??
                        'Kontak tidak ditemukan. Coba nama atau alias lain, atau buka Kontak Darurat.')
            : !isFinal
            ? 'Ucapan belum selesai diproses. Pilih nomor dan konfirmasi untuk menelepon.'
            : 'Kontak ditemukan. ${matches.length > 1 ? 'Ada beberapa kecocokan. Pilih tujuan yang tepat.' : 'Pilih nomor untuk membuka telepon.'}';
      });
      if (isFinal &&
          _choosingCall &&
          matches.length == 1 &&
          matches.single.numbers.length == 1) {
        final contact = matches.single;
        final exactName = [contact.name, ...contact.aliases].any(
          (name) =>
              normalizeContactText(name) == normalizeContactText(intent.query),
        );
        await _prepareCall(
          contact,
          contact.numbers.single,
          fromExactVoiceCommand:
              isFinal &&
              intent.type == VoiceIntentType.callContact &&
              exactName,
        );
      }
      return;
    }
    final choices =
        (intent.type == VoiceIntentType.callContact ||
            intent.type == VoiceIntentType.callEmergency ||
            intent.type == VoiceIntentType.findContact)
        ? [VoiceDestination.contacts]
        : intent.destinations;
    if (choices.length == 1) {
      await _open(choices.single);
      return;
    }
    unawaited(_silence());
    setState(() {
      _choices = choices;
      _outcome = choices.isEmpty
          ? VoiceMicrophoneState.notFound
          : VoiceMicrophoneState.choices;
      _message = choices.isEmpty
          ? 'Perintah belum dikenali. Coba ucapkan “panduan” atau “gunung” lagi.'
          : 'Ada beberapa fitur yang cocok. Pilih yang Anda maksud.';
    });
  }

  Future<void> _prepareCall(
    RanahContact contact,
    String number, {
    bool fromExactVoiceCommand = false,
  }) async {
    if (_busy || _opening) return;
    if (!contact.builtIn && widget.contacts?.restricted == true) {
      _privacyChanged();
      return;
    }
    _clearPendingCall();
    final request = VoiceCallRequest(
      contact: contact,
      number: number,
      expiresAt: DateTime.now().add(widget.confirmationDuration),
      direct:
          widget.directCalls?.eligible(
            contact,
            number,
            widget.contacts!.contacts,
          ) ??
          false,
    );
    if (fromExactVoiceCommand && request.direct) {
      _pendingCall = request;
      setState(() => _contactChoices = []);
      await _confirmCall();
      return;
    }
    final session = ++_session;
    setState(() {
      _pendingCall = request;
      _contactChoices = [];
      _busy = true;
      _outcome = VoiceMicrophoneState.found;
      _message =
          'Kontak ${contact.name} ditemukan. Apakah Anda ingin menelepon ${contact.name}?';
      _message +=
          ' Nomor $number. ${request.direct ? 'Setelah konfirmasi, Android akan diminta memulai panggilan langsung.' : 'Setelah konfirmasi, aplikasi telepon akan dibuka.'}';
    });
    _confirmationTimer = Timer(widget.confirmationDuration, () {
      if (mounted && identical(_pendingCall, request)) {
        _cancel();
        setState(
          () => _message =
              'Konfirmasi kedaluwarsa. Sebutkan kembali kontak tujuan.',
        );
      }
    });
    final quiet = await _silence();
    if (!mounted || session != _session) return;
    if (!quiet) {
      setState(() {
        _busy = false;
        _message =
            'Audio belum dapat dihentikan. Hentikan audio, lalu ulangi konfirmasi atau pilih Batal.';
      });
      return;
    }
    try {
      await widget.engine.speak(_message).timeout(const Duration(seconds: 3));
    } catch (_) {}
    if (!mounted || session != _session) return;
    // Stop any timed-out TTS before listening for the confirmation.
    final stopped = await _silence();
    if (!mounted || session != _session) return;
    setState(() => _busy = false);
    if (stopped) unawaited(_listen());
  }

  Future<void> _confirmCall() async {
    final request = _pendingCall;
    if (_opening) return;
    if (request == null && _lastDialNumber.isNotEmpty) return;
    if (request == null ||
        !request.validAt(DateTime.now(), widget.contacts?.contacts ?? [])) {
      _clearPendingCall();
      unawaited(_silence());
      setState(
        () => _message =
            'Tidak ada konfirmasi aktif. Sebutkan kembali kontak tujuan.',
      );
      return;
    }
    final session = ++_session;
    setState(() {
      _opening = true;
      _dialing = true;
      _busy = true;
      _listening = false;
      _message = request.direct
          ? 'Menyerahkan permintaan panggilan untuk ${request.contact.name}…'
          : 'Membuka dialer untuk ${request.contact.name}…';
    });
    final quiet = await _silence();
    if (!mounted || session != _session) return;
    if (!quiet) {
      _cancel();
      setState(
        () => _message =
            'Audio belum berhenti. Panggilan dibatalkan. Coba kembali setelah mikrofon berhenti.',
      );
      return;
    }
    if (!request.consume(DateTime.now(), widget.contacts!.contacts)) {
      _cancel();
      setState(
        () => _message =
            'Konfirmasi kedaluwarsa atau kontak berubah. Sebutkan kembali tujuan.',
      );
      return;
    }
    _clearPendingCall();
    setState(() => _lastDialNumber = request.number);
    try {
      VoiceCallOutcome outcome;
      if (widget.directCalls case final calls?) {
        outcome = await calls.execute(
          contact: request.contact,
          number: request.number,
          contacts: widget.contacts!.contacts,
          allowDirect: request.direct,
          requestId: request.requestId,
          canProceed: () =>
              mounted &&
              session == _session &&
              widget.contacts!.contacts.any(
                (c) =>
                    c.id == request.contact.id &&
                    c.name == request.contact.name &&
                    c.numbers.contains(request.number),
              ),
          onLocked: widget.contacts!.lock,
        );
      } else {
        await (widget.dialer ?? openPhoneDialer)(
          request.number,
        ).timeout(const Duration(seconds: 5));
        outcome = VoiceCallOutcome.dialer;
      }
      if (!mounted || session != _session) return;
      setState(() {
        _busy = false;
        _opening = false;
        _dialing = false;
        _outcome = outcome == VoiceCallOutcome.uncertain
            ? VoiceMicrophoneState.error
            : VoiceMicrophoneState.found;
        _message = switch (outcome) {
          VoiceCallOutcome.dialer =>
            'Permintaan membuka dialer dikirim. Tekan tombol panggil di aplikasi telepon untuk melanjutkan.',
          VoiceCallOutcome.submitted =>
            'Permintaan panggilan diserahkan ke Android. Status tersambung belum diketahui.',
          VoiceCallOutcome.uncertain =>
            'Status permintaan panggilan tidak pasti. Periksa aplikasi telepon. RANAH tidak mencoba ulang otomatis.',
        };
      });
    } catch (_) {
      if (!mounted || session != _session) return;
      setState(() {
        _busy = false;
        _opening = false;
        _dialing = false;
        _outcome = VoiceMicrophoneState.error;
        _message =
            'Dialer belum dapat dibuka. Gunakan atau salin nomor yang ditampilkan.';
      });
      await showPhoneFallback(
        context,
        request.number,
        repository: request.contact.builtIn ? null : widget.contacts,
      );
    }
  }

  Future<void> _open(VoiceDestination destination) async {
    if (_opening) return;
    _clearPendingCall();
    final session = ++_session;
    _timeout?.cancel();
    setState(() {
      _opening = true;
      _busy = true;
      _listening = false;
      _message = '${destination.label} dibuka.';
    });
    final quiet = await _silence();
    if (!mounted || session != _session) return;
    try {
      if (quiet)
        await widget.engine.speak(_message).timeout(const Duration(seconds: 3));
    } catch (_) {
      // Text and navigation remain usable when Indonesian TTS is unavailable.
    }
    if (!mounted || session != _session) return;
    Navigator.of(context).pop(destination);
  }

  IconData _icon(VoiceDestination destination) => switch (destination) {
    VoiceDestination.home => Icons.home_outlined,
    VoiceDestination.guide => Icons.health_and_safety_outlined,
    VoiceDestination.map => Icons.map_outlined,
    VoiceDestination.activity => Icons.landscape_outlined,
    VoiceDestination.contacts => Icons.phone_in_talk_outlined,
    VoiceDestination.news => Icons.newspaper_outlined,
    VoiceDestination.notifications => Icons.notifications_outlined,
    VoiceDestination.menu => Icons.grid_view_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: tokens.pageGradient),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Navigasi Suara',
                        style: TextStyle(
                          color: tokens.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.explainNavigation
                            ? 'Mau buka fitur apa?'
                            : 'Bicara ke RANAH',
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontFamily: 'Georgia',
                          fontSize: 30,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup suara',
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                    foregroundColor: tokens.textPrimary,
                    backgroundColor: tokens.accentSoft,
                  ),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Center(
              child: FilledButton(
                key: const ValueKey('voice-start'),
                onPressed: _busy ? null : _listen,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  foregroundColor: tokens.accent,
                  disabledForegroundColor: tokens.textSecondary,
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VoiceMicrophone(
                      state: _micState,
                      soundLevel: widget.engine is VoiceCaptureLevel
                          ? (widget.engine as VoiceCaptureLevel).soundLevel
                          : null,
                    ),
                    Text(
                      _listening
                          ? 'Sedang mendengarkan'
                          : _busy
                          ? 'Sedang memproses'
                          : _outcome == VoiceMicrophoneState.error ||
                                _outcome == VoiceMicrophoneState.notFound
                          ? 'Coba lagi'
                          : 'Mulai bicara',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_busy) ...[
              Semantics(
                key: const ValueKey('voice-activity'),
                liveRegion: true,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ExcludeSemantics(
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          value: MediaQuery.disableAnimationsOf(context)
                              ? 1
                              : null,
                          strokeWidth: 2.5,
                          color: tokens.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        _opening
                            ? (_dialing
                                  ? 'Menyiapkan telepon…'
                                  : 'Membuka fitur…')
                            : _searchingContacts
                            ? 'Mencari kontak…'
                            : _listening
                            ? (_words.isEmpty
                                  ? 'Mendengarkan…'
                                  : 'Mengenali ucapan…')
                            : _captureStarted
                            ? 'Mencari fitur…'
                            : 'Menyiapkan mikrofon…',
                        style: TextStyle(
                          color: tokens.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            Semantics(
              liveRegion: true,
              child: Text(
                _message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 18,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (_pendingCall case final request?) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(
                  'Konfirmasi tujuan: ${request.contact.name}\n${request.number}\n${request.contact.category.label} · ${request.contact.builtIn ? 'Kontak bawaan' : 'Ditambahkan pengguna'}\nMode: ${request.direct ? 'Panggilan langsung Android' : 'Buka dialer'}\nUcapkan “ya, telepon” atau “batal”. Konfirmasi berlaku ${widget.confirmationDuration.inSeconds} detik.',
                  key: const ValueKey('voice-call-target'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 16,
                    height: 1.5,
                  ),
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  FilledButton(
                    key: const ValueKey('voice-confirm-call'),
                    style: FilledButton.styleFrom(
                      backgroundColor: tokens.accent,
                      foregroundColor: tokens.onAccent,
                    ),
                    onPressed: _opening ? null : _confirmCall,
                    child: request.direct
                        ? Tooltip(
                            message:
                                'Konfirmasi panggilan langsung ke ${request.contact.name} di ${request.number}',
                            child: const Text('Telepon sekarang'),
                          )
                        : const Text('Buka dialer'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: tokens.eruption,
                    ),
                    onPressed: _cancel,
                    child: const Text('Batal'),
                  ),
                ],
              ),
            ],
            if (_lastDialNumber.isNotEmpty) ...[
              const SizedBox(height: 12),
              SelectableText(
                'Nomor tujuan: $_lastDialNumber',
                textAlign: TextAlign.center,
                style: TextStyle(color: tokens.textPrimary),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: tokens.accent),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _lastDialNumber));
                  if (mounted)
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Nomor disalin.')),
                    );
                },
                icon: const Icon(Icons.copy),
                label: const Text('Salin nomor tujuan'),
              ),
            ],
            for (final contact in _contactChoices) ...[
              const SizedBox(height: 12),
              Text(
                '${contact.name} · ${contact.category.label}${contact.region.isEmpty ? '' : ' · ${contact.region}'}',
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              for (final number in contact.numbers)
                OutlinedButton(
                  key: ValueKey('voice-contact-${contact.id}-$number'),
                  onPressed: _busy ? null : () => _prepareCall(contact, number),
                  child: Text(
                    '${_choosingCall ? 'Pilih' : 'Telepon'} $number',
                    style: TextStyle(color: tokens.accent),
                  ),
                ),
            ],
            if (_words.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: tokens.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tokens.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ucapan Anda',
                      style: TextStyle(color: tokens.textMuted, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '“$_words”',
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            if (_outcome == VoiceMicrophoneState.error &&
                _recovery?.hasAndroidSettings == true &&
                _recovery?.recognitionFailure != null)
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: tokens.accent),
                onPressed: _openRecognitionSettings,
                icon: const Icon(Icons.settings_outlined),
                label: Text(
                  _recovery!.recognitionFailure!.problem ==
                          VoiceRecognitionProblem.permission
                      ? 'Buka pengaturan izin aplikasi'
                      : 'Buka pengaturan layanan suara',
                ),
              ),
            if (_busy)
              TextButton(
                onPressed: _cancel,
                style: TextButton.styleFrom(
                  foregroundColor: tokens.eruptionText,
                ),
                child: const Text('Hentikan suara'),
              ),
            if (_choices.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                '${_choices.length} fitur sesuai kata kunci',
                style: TextStyle(
                  color: tokens.accent,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              for (final choice in _choices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: tokens.surface,
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      key: ValueKey('voice-result-${choice.name}'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      leading: Icon(_icon(choice), color: tokens.accent),
                      title: Text(
                        choice.label,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          choice.description,
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: tokens.accent,
                      ),
                      onTap: _opening ? null : () => _open(choice),
                    ),
                  ),
                ),
            ] else if (!_busy && _words.isEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: tokens.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Contoh perintah',
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        for (final command in [
                          'buka peta',
                          'buka panduan',
                          if (widget.contacts != null) 'cari kontak ibu',
                          if (widget.contacts != null) 'telepon mama',
                        ])
                          Text(
                            '“$command”',
                            style: TextStyle(color: tokens.accent),
                          ),
                      ],
                    ),
                    if (widget.contacts != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Panggilan selalu menunggu konfirmasi tujuan.',
                        style: TextStyle(color: tokens.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            Text(
              'Mikrofon aktif hanya saat sesi suara. Ucapan bisa diproses secara daring.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.textMuted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            if (widget.contacts != null) ...[
              const SizedBox(height: 12),
              Center(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: tokens.accentSoft,
                    foregroundColor: tokens.accent,
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: _opening
                      ? null
                      : () => _open(VoiceDestination.contacts),
                  icon: const Icon(Icons.contacts_outlined),
                  label: const Text('Buka Kontak Darurat'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
