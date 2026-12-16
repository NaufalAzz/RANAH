import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ranah_theme_system.dart';
import 'weather_ambient_backdrop.dart';

/// Multi-layer weather glyph drawn from the real BMKG condition.
///
/// Stays crisp from 20 px to 64 px and works in both themes without any asset.
class RanahWeatherIcon extends StatelessWidget {
  const RanahWeatherIcon({
    required this.condition,
    this.size = 28,
    this.isDay = true,
    this.semanticLabel,
    super.key,
  });

  final String condition;
  final double size;
  final bool isDay;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final label = semanticLabel ?? condition;
    return Semantics(
      label: label.isEmpty ? null : label,
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _WeatherIconPainter(
            tokens: context.ranah,
            atmosphere: ranahWeatherAtmosphereFor(condition),
            isDay: isDay,
          ),
        ),
      ),
    );
  }
}

class _WeatherIconPainter extends CustomPainter {
  const _WeatherIconPainter({
    required this.tokens,
    required this.atmosphere,
    this.isDay = true,
  });

  final RanahThemeTokens tokens;
  final RanahWeatherAtmosphere atmosphere;
  final bool isDay;

  static const _gold = Color(0xFFFFB43D);
  static const _goldLight = Color(0xFFFFE7AE);
  static const _rain = Color(0xFF2E9BD6);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final cloudTop = tokens.blendColor(
      const Color(0xFFF7FBFE),
      const Color(0xFF40617C),
    );
    final cloudBottom = tokens.blendColor(
      const Color(0xFFB9CCDC),
      const Color(0xFF243C51),
    );

    switch (atmosphere) {
      case RanahWeatherAtmosphere.clear:
        if (isDay) {
          _sun(canvas, const Offset(50, 50), 27);
        } else {
          _moon(canvas, const Offset(50, 48), 26);
        }
        break;
      case RanahWeatherAtmosphere.partlyCloudy:
        if (isDay) {
          _sun(canvas, const Offset(66, 34), 21);
        } else {
          _moon(canvas, const Offset(66, 32), 20);
        }
        _cloud(canvas, const Offset(46, 62), 1, cloudTop, cloudBottom);
        break;
      case RanahWeatherAtmosphere.cloudy:
        _cloud(canvas, const Offset(58, 40), .72, cloudTop, cloudBottom);
        _cloud(canvas, const Offset(44, 62), 1, cloudTop, cloudBottom);
        break;
      case RanahWeatherAtmosphere.rain:
        _cloud(canvas, const Offset(48, 50), 1, cloudTop, cloudBottom);
        _drops(canvas, 3, heavy: false);
        break;
      case RanahWeatherAtmosphere.storm:
        _sun(canvas, const Offset(76, 22), 13, faded: true);
        _cloud(canvas, const Offset(46, 48), 1, cloudTop, cloudBottom);
        _drops(canvas, 4, heavy: true);
        _bolt(canvas);
        break;
      case RanahWeatherAtmosphere.mist:
        _cloud(canvas, const Offset(48, 42), .92, cloudTop, cloudBottom);
        _mistBars(canvas);
        break;
      case RanahWeatherAtmosphere.neutral:
        _cloud(canvas, const Offset(50, 54), .95, cloudTop, cloudBottom);
        break;
    }
    canvas.restore();
  }

  void _sun(Canvas canvas, Offset center, double radius, {bool faded = false}) {
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          _gold.withValues(alpha: faded ? .22 : .45),
          _gold.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 1.9));
    canvas.drawCircle(center, radius * 1.9, glow);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _goldLight,
            _gold.withValues(alpha: faded ? .7 : 1),
          ],
          stops: const [.28, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    if (faded) return;
    final ray = Paint()
      ..color = _gold.withValues(alpha: .8)
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      canvas.drawLine(
        center + Offset(math.cos(angle), math.sin(angle)) * (radius * 1.38),
        center + Offset(math.cos(angle), math.sin(angle)) * (radius * 1.78),
        ray,
      );
    }
  }

  void _moon(Canvas canvas, Offset center, double radius) {
    final disc = Rect.fromCircle(center: center, radius: radius);
    final cut = Rect.fromCircle(
      center: center + Offset(radius * .52, -radius * .18),
      radius: radius * .88,
    );
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(disc),
      Path()..addOval(cut),
    );
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFBFDDF5).withValues(alpha: .3),
          const Color(0xFFBFDDF5).withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 1.9));
    canvas.drawCircle(center, radius * 1.9, glow);
    canvas.drawPath(crescent, Paint()..color = const Color(0xFFE9F4FF));
  }

  void _cloud(
    Canvas canvas,
    Offset center,
    double scale,
    Color top,
    Color bottom,
  ) {
    final path = Path()
      ..addOval(
        Rect.fromCenter(
          center: center.translate(-24 * scale, 8 * scale),
          width: 40 * scale,
          height: 30 * scale,
        ),
      )
      ..addOval(
        Rect.fromCenter(
          center: center.translate(0, -10 * scale),
          width: 46 * scale,
          height: 42 * scale,
        ),
      )
      ..addOval(
        Rect.fromCenter(
          center: center.translate(24 * scale, 6 * scale),
          width: 38 * scale,
          height: 30 * scale,
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center.translate(0, 16 * scale),
            width: 76 * scale,
            height: 26 * scale,
          ),
          Radius.circular(13 * scale),
        ),
      );
    final rect = Rect.fromCenter(
      center: center,
      width: 84 * scale,
      height: 58 * scale,
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(rect),
    );
    // Top-lit lip keeps the cloud volumetric instead of flat.
    canvas.drawOval(
      Rect.fromCenter(
        center: center.translate(-4 * scale, -16 * scale),
        width: 30 * scale,
        height: 14 * scale,
      ),
      Paint()..color = Colors.white.withValues(alpha: tokens.blend(.55, .16)),
    );
  }

  void _drops(Canvas canvas, int count, {required bool heavy}) {
    final paint = Paint()
      ..color = _rain
      ..strokeWidth = heavy ? 6 : 5.2
      ..strokeCap = StrokeCap.round;
    final glow = Paint()
      ..color = _rain.withValues(alpha: .25)
      ..strokeWidth = (heavy ? 6 : 5.2) * 2.2
      ..strokeCap = StrokeCap.round;
    final spacing = 74 / (count + 1);
    for (var i = 0; i < count; i++) {
      final x = 14.0 + spacing * (i + 1);
      final start = Offset(x, 68 + (i.isOdd ? 4 : 0));
      final end = start.translate(-6, heavy ? 17 : 13);
      canvas.drawLine(start, end, glow);
      canvas.drawLine(start, end, paint);
    }
  }

  void _bolt(Canvas canvas) {
    final path = Path()
      ..moveTo(58, 60)
      ..lineTo(46, 80)
      ..lineTo(55, 79)
      ..lineTo(48, 96)
      ..lineTo(68, 72)
      ..lineTo(59, 73)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_gold, Color(0xFFFF8A1F)],
        ).createShader(const Rect.fromLTWH(44, 58, 26, 40)),
    );
  }

  void _mistBars(Canvas canvas) {
    final paint = Paint()
      ..color = tokens
          .blendColor(const Color(0xFF7E94A8), const Color(0xFFB8D4E6))
          .withValues(alpha: .62)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final y = 64.0 + i * 11;
      final inset = i.isOdd ? 20.0 : 14.0;
      canvas.drawLine(Offset(inset, y), Offset(100 - inset, y), paint);
    }
  }

  @override
  bool shouldRepaint(_WeatherIconPainter oldDelegate) =>
      oldDelegate.atmosphere != atmosphere || oldDelegate.tokens != tokens;
}
