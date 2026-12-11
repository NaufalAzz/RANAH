import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../services/voice_hint_preferences.dart';

class VoiceNavigationHint extends StatefulWidget {
  const VoiceNavigationHint({
    required this.onOpen,
    this.readDismissed = voiceHintDismissed,
    this.saveDismissed = dismissVoiceHint,
    super.key,
  });

  final VoidCallback onOpen;
  final bool Function() readDismissed;
  final VoidCallback saveDismissed;

  @override
  State<VoiceNavigationHint> createState() => _VoiceNavigationHintState();
}

class _VoiceNavigationHintState extends State<VoiceNavigationHint> {
  late bool _dismissed = widget.readDismissed();

  void _dismiss() {
    widget.saveDismissed();
    setState(() => _dismissed = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();
    final tokens = context.ranah;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        key: const ValueKey('voice-navigation-hint'),
        color: tokens.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: tokens.line),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextButton.icon(
                key: const ValueKey('voice-hint-try'),
                onPressed: () {
                  _dismiss();
                  widget.onOpen();
                },
                style: TextButton.styleFrom(
                  foregroundColor: tokens.textPrimary,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  minimumSize: const Size(48, 48),
                ),
                icon: Icon(Icons.mic_rounded, color: tokens.accent),
                label: const Text(
                  'Buka fitur dengan suara. Coba Navigasi Suara, lalu ucapkan “buka peta” atau “buka panduan”.',
                  style: TextStyle(height: 1.4),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Tutup petunjuk Navigasi Suara',
              onPressed: _dismiss,
              color: tokens.textSecondary,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.close_rounded),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
