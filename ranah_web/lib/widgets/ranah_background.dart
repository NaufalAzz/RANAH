import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

/// Ink background with a faint topographic contour pattern: the one visual
/// signature that belongs to a volcano map, kept at hairline strength.
class RanahBackground extends StatelessWidget {
  const RanahBackground({
    required this.child,
    this.showContours = true,
    super.key,
  });

  final Widget child;
  final bool showContours;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: tokens.pageGradient),
      child: CustomPaint(
        painter: showContours
            ? _ContourPainter(color: tokens.contourColor)
            : null,
        child: child,
      ),
    );
  }
}

class _ContourPainter extends CustomPainter {
  const _ContourPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;
    final origin = Offset(size.width * .78, size.height * .2);
    for (var ring = 0; ring < 7; ring++) {
      final radius = 90.0 + ring * 46;
      final path = Path();
      for (var step = 0; step <= 64; step++) {
        final angle = step / 64 * math.pi * 2;
        final bump = 1 + .16 * math.sin(angle * 3 + ring);
        final point = origin + Offset.fromDirection(angle, radius * bump);
        if (step == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_ContourPainter oldDelegate) => oldDelegate.color != color;
}
