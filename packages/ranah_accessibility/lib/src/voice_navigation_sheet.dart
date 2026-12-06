import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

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
}) => showModalBottomSheet<VoiceDestination>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: const Color(0xFF0C2B45),
  barrierColor: const Color(0xAA030919),
  constraints: const BoxConstraints(maxWidth: 600),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  clipBehavior: Clip.antiAlias,
  builder: (context) => Theme(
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
  ),
);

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
          _clearPendingCall();
          _session++;
          _timeout?.cancel();
          if (!canReviewContact) unawaited(_silence());
          setState(() {
            _listening = false;
            _busy = false;
            _outcome = VoiceMicrophoneState.notFound;
            _message = 'Sesi selesai. Tekan mikrofon untuk mencoba lagi.';
          });
          if (canReviewContact) {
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
  Widget build(BuildContext context) => SizedBox(
    height: math.min(MediaQuery.sizeOf(context).height * .88, 740.0),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF192B48), Color(0xFF102E46), Color(0xFF153D58)],
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0x558EABC6),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'NAVIGASI SUARA',
                        style: TextStyle(
                          color: Color(0xFF9FDCE6),
                          fontSize: 12,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.explainNavigation
                            ? 'Mau buka fitur apa?'
                            : 'Bicara ke RANAH',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup suara',
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: const Color(0x223CA2B5),
                  ),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            if (widget.explainNavigation) ...[
              const SizedBox(height: 12),
              Text(
                widget.contacts == null
                    ? 'Tekan mikrofon, lalu sebutkan tujuan Anda. Misalnya, “buka peta” atau “buka panduan”.'
                    : 'Sebutkan fitur atau kontak tujuan. Misalnya, “buka peta” atau “telepon mama”.',
                style: TextStyle(color: Color(0xFFC5D6E4), height: 1.5),
              ),
            ],
            const SizedBox(height: 26),
            if (widget.explainNavigation || widget.contacts != null)
              Center(
                child: VoiceMicrophone(
                  state: _micState,
                  soundLevel: widget.engine is VoiceCaptureLevel
                      ? (widget.engine as VoiceCaptureLevel).soundLevel
                      : null,
                ),
              )
            else
              Center(
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0x1133C5D3),
                    border: Border.all(
                      color: _listening
                          ? const Color(0xFF8DE5EC)
                          : const Color(0x554F899F),
                      width: 2,
                    ),
                  ),
                  child: Container(
                    width: 94,
                    height: 94,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFF32687C), Color(0xFF253A62)],
                      ),
                    ),
                    child: Icon(
                      _listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                      size: 48,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 22),
            if (widget.explainNavigation && _busy) ...[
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
                          color: const Color(0xFF8DE5EC),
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
                        style: const TextStyle(
                          color: Color(0xFF9FDCE6),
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
                style: const TextStyle(
                  color: Colors.white,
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
                  style: const TextStyle(
                    color: Colors.white,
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
                      backgroundColor: const Color(0xFF8DE5EC),
                      foregroundColor: const Color(0xFF0C2B45),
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
                      foregroundColor: const Color(0xFFFFBAC2),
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
                style: const TextStyle(color: Colors.white),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF9FDCE6),
                ),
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
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              for (final number in contact.numbers)
                OutlinedButton(
                  key: ValueKey('voice-contact-${contact.id}-$number'),
                  onPressed: _busy ? null : () => _prepareCall(contact, number),
                  child: Text(
                    '${_choosingCall ? 'Pilih' : 'Telepon'} $number',
                    style: const TextStyle(color: Color(0xFF8DE5EC)),
                  ),
                ),
            ],
            if (_words.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF123D5B),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF37617F)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ucapan Anda',
                      style: TextStyle(color: Color(0xFFA8CADB), fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '“$_words”',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const ValueKey('voice-start'),
              onPressed: _busy ? null : _listen,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8DE5EC),
                foregroundColor: const Color(0xFF0C2B45),
                disabledBackgroundColor: const Color(0xFF274D66),
                disabledForegroundColor: const Color(0xFFC4D9E5),
                minimumSize: const Size(48, 56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.mic_rounded),
              label: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _listening
                      ? 'Sedang mendengarkan'
                      : _outcome == VoiceMicrophoneState.error
                      ? 'Coba lagi'
                      : 'Mulai bicara',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            if (_outcome == VoiceMicrophoneState.error &&
                _recovery?.hasAndroidSettings == true &&
                _recovery?.recognitionFailure != null)
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF9FDCE6),
                ),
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
                  foregroundColor: const Color(0xFFFFBAC2),
                ),
                child: const Text('Hentikan suara'),
              ),
            if (_choices.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                '${_choices.length} fitur sesuai kata kunci',
                style: const TextStyle(
                  color: Color(0xFF9FDCE6),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              for (final choice in _choices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: const Color(0xFF163F60),
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      key: ValueKey('voice-result-${choice.name}'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      leading: Icon(
                        _icon(choice),
                        color: const Color(0xFF9FDCE6),
                      ),
                      title: Text(
                        choice.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          choice.description,
                          style: const TextStyle(
                            color: Color(0xFFC5D6E4),
                            fontSize: 14,
                          ),
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFF9FDCE6),
                      ),
                      onTap: _opening ? null : () => _open(choice),
                    ),
                  ),
                ),
            ] else if (!_busy && _words.isEmpty) ...[
              const SizedBox(height: 14),
              Text(
                widget.contacts == null
                    ? 'Misalnya: “Saya ingin membuka peta, tolong buka peta ya”.\nJika ada beberapa fitur yang cocok, pilih tujuan Anda.'
                    : 'Coba “buka peta”, “cari kontak ibu”, atau “telepon mama”.\nPanggilan selalu menunggu konfirmasi tujuan.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFFC5D6E4),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
            const SizedBox(height: 22),
            const Text(
              'Mikrofon hanya aktif selama sesi suara. Pengenalan ucapan dapat memakai layanan daring perangkat atau browser.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFFB0CBDD),
                fontSize: 13,
                height: 1.5,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF9FDCE6),
              ),
              child: const Text('Kembali ke aplikasi'),
            ),
            if (widget.contacts != null)
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF9FDCE6),
                ),
                onPressed: _opening
                    ? null
                    : () => _open(VoiceDestination.contacts),
                icon: const Icon(Icons.contacts_outlined),
                label: const Text('Buka Kontak Darurat'),
              ),
          ],
        ),
      ),
    ),
  );
}
