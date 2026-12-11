import 'package:flutter/material.dart';

import 'ranah_theme_system.dart';

/// Illustrative coastline with an official Level I–IV key.
///
/// It is deliberately not a live map: no routes, markers or hazard positions
/// are drawn. Pass `showLegend: false` in thumbnails too small for the key.
class EvacuationMapPreview extends StatelessWidget {
  const EvacuationMapPreview({this.showLegend = true, super.key});

  final bool showLegend;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    // AspectRatio keeps intrinsics working (IntrinsicHeight callers) and gives
    // thumbnails a height when the parent leaves it unbounded.
    return AspectRatio(
      aspectRatio: 1.7,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: tokens.blendColor(
              RanahThemeTokens.light.surfaceRaised,
              RanahThemeTokens.dark.surface,
            ),
          ),
          Positioned.fill(
            child: Image.asset(
              'assets/indonesia-coastline.webp',
              package: 'ranah_accessibility',
              color: tokens.accent,
              colorBlendMode: BlendMode.srcIn,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: _GridPainter(tokens.line)),
              ),
            ),
          ),
          if (showLegend)
            Positioned(left: 12, bottom: 12, child: _Legend(tokens: tokens)),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.tokens});

  final RanahThemeTokens tokens;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: tokens.surface.withValues(alpha: .93),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: tokens.line),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(9, 7, 11, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ilustrasi peta',
            style: TextStyle(
              color: tokens.textMuted,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: .6,
            ),
          ),
          const SizedBox(height: 4),
          for (final (label, color) in [
            ('I Normal', tokens.safe),
            ('II Waspada', tokens.warning),
            ('III Siaga', tokens.watch),
            ('IV Awas', tokens.eruption),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 7, color: color),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _GridPainter extends CustomPainter {
  const _GridPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: .55)
      ..strokeWidth = 1;
    const step = 44.0;
    for (var x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => oldDelegate.color != color;
}
