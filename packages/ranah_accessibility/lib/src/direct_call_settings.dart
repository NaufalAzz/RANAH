import 'package:flutter/material.dart';
import 'direct_voice_call.dart';
import 'contact_repository.dart';
import 'contact_privacy_settings.dart';
import 'ranah_theme_system.dart';

class DirectCallSettings extends StatefulWidget {
  const DirectCallSettings({required this.calls, this.repository, super.key});
  final DirectVoiceCall calls;
  final ContactRepository? repository;
  @override
  State<DirectCallSettings> createState() => _DirectCallSettingsState();
}

class _DirectCallSettingsState extends State<DirectCallSettings>
    with WidgetsBindingObserver {
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) _load();
  }

  Future<void> _load([bool? enabled]) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (enabled == null) {
        await widget.calls.refresh();
      } else {
        await widget.calls.setEnabled(enabled);
      }
    } catch (_) {
      if (mounted)
        _error =
            'Pengaturan belum dapat diperbarui. Gunakan dialer standar dan coba lagi.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final status = widget.calls.status;
    final permission = switch (status.permission) {
      'granted' => 'Izin telepon diberikan.',
      'denied' => 'Izin telepon belum diberikan. Aktifkan untuk meminta izin.',
      'permanentlyDenied' =>
        'Izin telepon ditolak permanen. Ubah melalui Pengaturan Android > Aplikasi > RANAH > Izin.',
      _ => 'Status izin telepon belum tersedia.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pengaturan Suara dan Privasi',
          style: TextStyle(
            fontSize: 20,
            color: tokens.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        Tooltip(
          message:
              'Di Android, perintah suara dengan nama atau alias yang cocok bisa langsung menelepon kontak pribadi tanpa konfirmasi. Biaya operator dapat berlaku.',
          child: SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: tokens.accent,
            title: Text(
              'Panggilan langsung melalui suara',
              style: TextStyle(color: tokens.textPrimary),
            ),
            value: status.enabled,
            onChanged:
                !_busy &&
                    widget.calls.available &&
                    (status.supported || status.enabled)
                ? (value) => _load(value)
                : null,
          ),
        ),
        Text(
          'Nonaktif secara default. Saat aktif, ucapkan “telpon” diikuti nama atau alias kontak pribadi yang disimpan dan hanya punya satu nomor. Jika ada beberapa pilihan, pilih tujuan dan konfirmasi. Nomor darurat dan layanan tetap membuka dialer setelah konfirmasi.',
          style: TextStyle(color: tokens.textSecondary, height: 1.5),
        ),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            !widget.calls.available
                ? 'Khusus Android. Web dan iOS menggunakan aplikasi telepon melalui tel:.'
                : !status.supported && !_busy
                ? 'Panggilan langsung tidak tersedia pada perangkat ini. Dialer standar tetap tersedia.'
                : permission,
            style: TextStyle(color: tokens.textPrimary),
          ),
        ),
        if (_busy)
          Semantics(
            liveRegion: true,
            child: Text(
              'Memperbarui pengaturan…',
              style: TextStyle(color: tokens.textSecondary),
            ),
          ),
        if (_busy && !MediaQuery.disableAnimationsOf(context))
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(),
          ),
        if (_error != null)
          Text(_error!, style: TextStyle(color: tokens.eruption)),
        if (!_busy && widget.calls.available)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: tokens.accent),
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Periksa ulang izin'),
          ),
        if (widget.repository case final repository?) ...[
          const SizedBox(height: 16),
          ContactPrivacySettings(repository: repository),
        ],
      ],
    );
  }
}
