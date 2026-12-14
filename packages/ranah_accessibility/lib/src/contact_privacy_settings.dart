import 'package:flutter/material.dart';
import 'contact_repository.dart';
import 'ranah_theme_system.dart';

class ContactPrivacySettings extends StatefulWidget {
  const ContactPrivacySettings({required this.repository, super.key});
  final ContactRepository repository;
  @override
  State<ContactPrivacySettings> createState() => _ContactPrivacySettingsState();
}

class _ContactPrivacySettingsState extends State<ContactPrivacySettings> {
  bool _busy = false;
  String? _message;
  @override
  void initState() {
    super.initState();
    widget.repository.load();
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await operation();
    } catch (_) {
      if (mounted)
        _message =
            'Perubahan privasi belum berhasil. Data tidak dihapus otomatis. Coba kembali.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _erase() async {
    if (_busy || widget.repository.restricted) return;
    final tokens = context.ranah;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        backgroundColor: tokens.surfaceRaised,
        titleTextStyle: TextStyle(
          color: tokens.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(color: tokens.textSecondary, fontSize: 16),
        title: const Text('Hapus seluruh kontak tambahan?'),
        content: const Text(
          'Kontak pribadi dan bantuan daerah yang Anda tambahkan beserta alias dan favoritnya akan dihapus dari perangkat/profil browser ini. Kontak resmi tetap tersedia. Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: tokens.accent),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: tokens.accent,
              foregroundColor: tokens.onAccent,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus kontak lokal'),
          ),
        ],
      ),
    );
    if (approved == true && mounted)
      await _run(() async {
        await widget.repository.deleteAllAdditional();
        if (mounted)
          setState(() => _message = 'Kontak tambahan lokal telah dihapus.');
      });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return TextButtonTheme(
      data: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: tokens.accent),
      ),
      child: AnimatedBuilder(
        animation: widget.repository,
        builder: (context, _) {
          final repo = widget.repository;
          final text = TextStyle(color: tokens.textSecondary, height: 1.5);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Privasi kontak',
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Kontak pribadi dan bantuan daerah tambahan hanya tersimpan pada perangkat atau profil browser ini. RANAH tidak mengirim atau menyinkronkan kontak tersebut ke server.',
                style: text,
              ),
              Text(
                'Orang yang memakai perangkat atau profil browser yang sama mungkin dapat melihat kontak Anda apabila perlindungan tambahan tidak diaktifkan. Menghapus data aplikasi/browser dapat menghilangkan kontak tanpa pemulihan.',
                style: text,
              ),
              Text(
                'Audio/transkripsi pengenalan suara dapat diproses layanan OS atau browser sesuai izin mikrofon. Tidak ada sinkronisasi buku kontak melalui server RANAH.',
                style: text,
              ),
              if (repo.nativeProtection) ...[
                Tooltip(
                  message:
                      'Gunakan kredensial perangkat. RANAH tidak membuat atau menyimpan PIN Anda. Kontak resmi tetap tersedia.',
                  child: SwitchListTile.adaptive(
                    activeThumbColor: tokens.accent,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Lindungi kontak tambahan',
                      style: TextStyle(color: tokens.textPrimary),
                    ),
                    value: repo.protectionEnabled,
                    onChanged:
                        !_busy && repo.privacyReady && repo.supportsProtection
                        ? (enabled) => _run(() => repo.setProtection(enabled))
                        : null,
                  ),
                ),
                Text(
                  repo.restricted
                      ? 'Kontak tambahan terkunci atau belum dapat dibaca. Buka perlindungan untuk mengaksesnya.'
                      : 'Kontak tambahan dapat diakses pada sesi ini.',
                  style: text,
                ),
                Text(
                  'Gunakan PIN/pola/sandi perangkat pada Android; iOS dapat menawarkan biometrik atau kode perangkat. Kunci kembali saat aplikasi berada di latar atau setelah dua menit. Mengetahui kunci perangkat juga dapat memberikan akses.',
                  style: text,
                ),
                if (repo.privacyReady && !repo.supportsProtection)
                  Text(
                    'Atur kunci layar perangkat terlebih dahulu. Perlindungan belum tersedia pada perangkat ini.',
                    style: text,
                  ),
                if (repo.protectionEnabled && !repo.restricted)
                  TextButton.icon(
                    onPressed: _busy ? null : repo.lock,
                    icon: const Icon(Icons.lock),
                    label: const Text('Kunci kontak sekarang'),
                  ),
                if (repo.restricted)
                  TextButton.icon(
                    onPressed: _busy ? null : () => _run(repo.unlock),
                    icon: const Icon(Icons.lock_open),
                    label: const Text('Buka perlindungan kontak'),
                  ),
              ] else
                Text(
                  'Browser: penyimpanan kontak tidak terenkripsi oleh RANAH. Kunci browser tidak disediakan karena skrip/XSS dan DevTools pada origin ini dapat mengakses data. Gunakan profil browser pribadi; jangan menganggap tab atau jendela baru sebagai pengguna terpisah.',
                  style: text,
                ),
              Tooltip(
                message:
                    'Hanya menghapus kontak tambahan pada penyimpanan ini setelah konfirmasi.',
                child: TextButton.icon(
                  onPressed:
                      _busy ||
                          repo.restricted ||
                          !repo.loaded ||
                          repo.error != null
                      ? null
                      : _erase,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Hapus seluruh kontak tambahan lokal'),
                ),
              ),
              if (_busy)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    'Memperbarui privasi…',
                    style: TextStyle(color: tokens.textPrimary),
                  ),
                ),
              if (_message != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _message!,
                    style: TextStyle(color: tokens.textPrimary),
                  ),
                ),
              if (repo.error != null) Text(repo.error!, style: text),
            ],
          );
        },
      ),
    );
  }
}

class ContactAccessGuard extends StatefulWidget {
  const ContactAccessGuard({
    required this.repository,
    required this.child,
    super.key,
  });
  final ContactRepository repository;
  final Widget child;
  @override
  State<ContactAccessGuard> createState() => _ContactAccessGuardState();
}

class _ContactAccessGuardState extends State<ContactAccessGuard> {
  bool _closing = false;
  @override
  void initState() {
    super.initState();
    widget.repository.addListener(_changed);
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    if (widget.repository.restricted && !_closing) {
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final route = ModalRoute.of(context);
        if (route != null && route.isCurrent) Navigator.of(context).pop();
      });
    }
  }

  @override
  void dispose() {
    widget.repository.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.repository.restricted && !_closing)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _changed();
      });
    return widget.repository.restricted
        ? const SizedBox.shrink()
        : widget.child;
  }
}
