import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'ranah_theme_system.dart';

enum VoiceMicrophoneState {
  idle,
  listening,
  processing,
  found,
  choices,
  notFound,
  error,
}

class VoiceMicrophone extends StatefulWidget {
  const VoiceMicrophone({required this.state, this.soundLevel, super.key});

  final VoiceMicrophoneState state;
  final ValueListenable<double?>? soundLevel;

  @override
  State<VoiceMicrophone> createState() => _VoiceMicrophoneState();
}

class _VoiceMicrophoneState extends State<VoiceMicrophone>
    with SingleTickerProviderStateMixin {
  late final _waves = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  bool get _animate =>
      widget.state == VoiceMicrophoneState.listening &&
      !MediaQuery.disableAnimationsOf(context);

  void _sync() {
    if (_animate) {
      if (!_waves.isAnimating) _waves.repeat();
    } else {
      _waves.stop();
      _waves.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant VoiceMicrophone oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _waves.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final idle = widget.state == VoiceMicrophoneState.idle;
    final color = switch (widget.state) {
      VoiceMicrophoneState.idle ||
      VoiceMicrophoneState.listening => tokens.accent,
      VoiceMicrophoneState.processing ||
      VoiceMicrophoneState.choices => tokens.accentWarm,
      VoiceMicrophoneState.found => tokens.safeText,
      VoiceMicrophoneState.notFound ||
      VoiceMicrophoneState.error => tokens.eruptionText,
    };
    final badge = switch (widget.state) {
      VoiceMicrophoneState.found => Icons.check_rounded,
      VoiceMicrophoneState.choices => Icons.list_rounded,
      VoiceMicrophoneState.notFound => Icons.question_mark_rounded,
      VoiceMicrophoneState.error => Icons.priority_high_rounded,
      VoiceMicrophoneState.processing => Icons.hourglass_top_rounded,
      _ => null,
    };
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 174,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (_animate)
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    key: const ValueKey('voice-ripples'),
                    painter: _VoiceRipplePainter(
                      _waves,
                      color,
                      widget.soundLevel,
                    ),
                  ),
                ),
              ),
            AnimatedContainer(
              key: const ValueKey('voice-mic-surface'),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: idle ? tokens.accentSoft : color.withValues(alpha: .07),
                border: Border.all(
                  color: color.withValues(alpha: .65),
                  width: 2,
                ),
              ),
              child: Container(
                width: 94,
                height: 94,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: idle ? tokens.accent : tokens.surfaceRaised,
                ),
                child: Icon(
                  Icons.mic_rounded,
                  color: idle ? tokens.onAccent : color,
                  size: 48,
                ),
              ),
            ),
            if (badge != null)
              Positioned(
                right: 28,
                bottom: 28,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tokens.surface,
                    border: Border.all(color: color),
                  ),
                  child: Icon(badge, size: 20, color: color),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _VoiceRipplePainter extends CustomPainter {
  _VoiceRipplePainter(this.animation, this.color, this.soundLevel)
    : super(
        repaint: Listenable.merge([
          animation,
          if (soundLevel != null) soundLevel,
        ]),
      );

  final Animation<double> animation;
  final Color color;
  final ValueListenable<double?>? soundLevel;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    for (var ring = 0; ring < 3; ring++) {
      final phase = (animation.value + ring / 3) % 1;
      final level = soundLevel?.value;
      final strength = level == null ? 1.0 : ((level + 2) / 12).clamp(.2, 1.0);
      final radius = size.shortestSide * (.31 + .17 * phase * strength);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withValues(alpha: .5 * (1 - phase)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VoiceRipplePainter oldDelegate) =>
      oldDelegate.animation != animation ||
      oldDelegate.color != color ||
      oldDelegate.soundLevel != soundLevel;
}
