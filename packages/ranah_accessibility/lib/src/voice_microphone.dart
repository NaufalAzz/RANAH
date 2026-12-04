import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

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
    final color = switch (widget.state) {
      VoiceMicrophoneState.idle => Colors.white,
      VoiceMicrophoneState.listening => const Color(0xFF8DE5EC),
      VoiceMicrophoneState.processing ||
      VoiceMicrophoneState.choices => const Color(0xFFFFD180),
      VoiceMicrophoneState.found => const Color(0xFF8DE6B4),
      VoiceMicrophoneState.notFound ||
      VoiceMicrophoneState.error => const Color(0xFFFFBAC2),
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
                child: CustomPaint(
                  key: const ValueKey('voice-ripples'),
                  painter: _VoiceRipplePainter(
                    _waves,
                    color,
                    widget.soundLevel,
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
                color: color.withValues(alpha: .07),
                border: Border.all(
                  color: color.withValues(alpha: .65),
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
                child: Icon(Icons.mic_rounded, color: color, size: 48),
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
                    color: const Color(0xFF102E46),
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
