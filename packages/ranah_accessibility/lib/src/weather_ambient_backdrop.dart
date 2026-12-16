import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ranah_theme_system.dart';

/// Atmospheric family derived from the real BMKG condition string.
enum RanahWeatherAtmosphere {
  rain,
  storm,
  clear,
  partlyCloudy,
  cloudy,
  mist,
  neutral,
}

RanahWeatherAtmosphere ranahWeatherAtmosphereFor(String? condition) {
  final value = (condition ?? '').toLowerCase();
  if (value.isEmpty) return RanahWeatherAtmosphere.neutral;
  // Thunder is only painted when BMKG literally reports it.
  if (value.contains('petir') ||
      value.contains('thunder') ||
      value.contains('badai')) {
    return RanahWeatherAtmosphere.storm;
  }
  if (value.contains('hujan') || value.contains('rain')) {
    return RanahWeatherAtmosphere.rain;
  }
  if (value.contains('kabut') ||
      value.contains('asap') ||
      value.contains('kabur') ||
      value.contains('mist') ||
      value.contains('fog')) {
    return RanahWeatherAtmosphere.mist;
  }
  if (value.contains('cerah berawan') || value.contains('partly')) {
    return RanahWeatherAtmosphere.partlyCloudy;
  }
  if (value.contains('cerah') ||
      value.contains('clear') ||
      value.contains('sun')) {
    return RanahWeatherAtmosphere.clear;
  }
  if (value.contains('berawan') || value.contains('cloud')) {
    return RanahWeatherAtmosphere.cloudy;
  }
  return RanahWeatherAtmosphere.neutral;
}

/// How much room the sky has. Card skies stay quiet behind text; the full
/// screen carries the weather moment.
enum RanahSkyIntensity { card, fullScreen }

/// Living BMKG sky: gradient, sun, layered clouds, visible rain and natural
/// lightning for storms only.
///
/// One controller drives one painter inside a [RepaintBoundary], so ticks never
/// rebuild the surrounding tree. Reduced motion paints a still frame.
class RanahLivingWeatherSky extends StatefulWidget {
  const RanahLivingWeatherSky({
    this.condition,
    this.isDay = true,
    this.borderRadius = BorderRadius.zero,
    this.intensity = RanahSkyIntensity.card,
    super.key,
  });

  final String? condition;
  final bool isDay;
  final BorderRadius borderRadius;
  final RanahSkyIntensity intensity;

  @override
  State<RanahLivingWeatherSky> createState() => _RanahLivingWeatherSkyState();
}

class _RanahLivingWeatherSkyState extends State<RanahLivingWeatherSky>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) {
      _controller.stop();
      _controller.value = .22;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final atmosphere = ranahWeatherAtmosphereFor(widget.condition);
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: widget.borderRadius,
        child: CustomPaint(
          painter: _SkyPainter(
            tokens: context.ranah,
            atmosphere: atmosphere,
            intensity: widget.intensity,
            isDay: widget.isDay,
            animation: _controller,
          ),
          isComplex: true,
          willChange: !_reduced,
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Backwards-compatible alias for the earlier, fainter backdrop.
class RanahWeatherAmbientBackdrop extends StatelessWidget {
  const RanahWeatherAmbientBackdrop({
    this.condition,
    this.borderRadius = BorderRadius.zero,
    super.key,
  });

  final String? condition;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) =>
      RanahLivingWeatherSky(condition: condition, borderRadius: borderRadius);
}

class _SkyPainter extends CustomPainter {
  _SkyPainter({
    required this.tokens,
    required this.atmosphere,
    required this.intensity,
    this.isDay = true,
    required this.animation,
  }) : super(repaint: animation);

  final RanahThemeTokens tokens;
  final RanahWeatherAtmosphere atmosphere;
  final RanahSkyIntensity intensity;
  final bool isDay;
  final Animation<double> animation;

  bool get _full => intensity == RanahSkyIntensity.fullScreen;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final t = animation.value;
    final (top, bottom) = _palette();
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(rect),
    );

    switch (atmosphere) {
      case RanahWeatherAtmosphere.clear:
        if (isDay) {
          _sun(canvas, size, t);
        } else {
          _stars(canvas, size);
          _moon(canvas, size, t);
        }
        break;
      case RanahWeatherAtmosphere.partlyCloudy:
        if (isDay) {
          _sun(canvas, size, t);
        } else {
          _stars(canvas, size);
          _moon(canvas, size, t);
        }
        _cloudBank(canvas, size, t, 3, .55);
        break;
      case RanahWeatherAtmosphere.cloudy:
        _cloudBank(canvas, size, t, 4, .8);
        break;
      case RanahWeatherAtmosphere.mist:
        _cloudBank(canvas, size, t, 3, .5);
        _mist(canvas, size, t);
        break;
      case RanahWeatherAtmosphere.rain:
        _cloudBank(canvas, size, t, 3, .95);
        _rain(canvas, size, t, .6);
        break;
      case RanahWeatherAtmosphere.storm:
        _cloudBank(canvas, size, t, 4, 1.15);
        _rain(canvas, size, t, 1);
        _lightning(canvas, size, t);
        break;
      case RanahWeatherAtmosphere.neutral:
        _cloudBank(canvas, size, t, 2, .35);
        break;
    }
  }

  /// Real sky tones blended by theme progress so light and dark stay calm.
  (Color, Color) _palette() {
    if (!isDay &&
        (atmosphere == RanahWeatherAtmosphere.clear ||
            atmosphere == RanahWeatherAtmosphere.partlyCloudy)) {
      return (
        tokens.blendColor(const Color(0xFF26496B), const Color(0xFF04101D)),
        tokens.blendColor(const Color(0xFF7FA4C2), const Color(0xFF020811)),
      );
    }
    return switch (atmosphere) {
      RanahWeatherAtmosphere.clear => (
        tokens.blendColor(const Color(0xFF9FD3F2), const Color(0xFF0B3350)),
        tokens.blendColor(const Color(0xFFE8F6FF), const Color(0xFF071E31)),
      ),
      RanahWeatherAtmosphere.partlyCloudy => (
        tokens.blendColor(const Color(0xFFB7D8EE), const Color(0xFF0E2B42)),
        tokens.blendColor(const Color(0xFFEDF6FD), const Color(0xFF0A1D2D)),
      ),
      RanahWeatherAtmosphere.cloudy => (
        tokens.blendColor(const Color(0xFFC7D6E3), const Color(0xFF18303F)),
        tokens.blendColor(const Color(0xFFF0F5F9), const Color(0xFF0B1823)),
      ),
      RanahWeatherAtmosphere.mist => (
        tokens.blendColor(const Color(0xFFDCE5EC), const Color(0xFF223542)),
        tokens.blendColor(const Color(0xFFF6F9FB), const Color(0xFF101F2A)),
      ),
      RanahWeatherAtmosphere.rain => (
        tokens.blendColor(const Color(0xFFA9C1D4), const Color(0xFF14293B)),
        tokens.blendColor(const Color(0xFFDFEAF3), const Color(0xFF091722)),
      ),
      RanahWeatherAtmosphere.storm => (
        tokens.blendColor(const Color(0xFF899FB2), const Color(0xFF0B1C2A)),
        tokens.blendColor(const Color(0xFFC7D6E2), const Color(0xFF050D16)),
      ),
      RanahWeatherAtmosphere.neutral => (tokens.surfaceRaised, tokens.surface),
    };
  }

  void _stars(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFE7F2FF).withValues(alpha: .7);
    const spots = [
      (.12, .18),
      (.28, .32),
      (.44, .12),
      (.58, .38),
      (.71, .22),
      (.86, .46),
      (.22, .55),
      (.52, .66),
      (.66, .08),
      (.92, .18),
    ];
    for (final (x, y) in spots) {
      canvas.drawCircle(
        Offset(size.width * x, size.height * y),
        _full ? 1.6 : 1.1,
        paint,
      );
    }
  }

  void _moon(Canvas canvas, Size size, double t) {
    final center = Offset(size.width * .8, size.height * .16);
    final glow = math.min(size.width, size.height) * (_full ? .7 : .55);
    canvas.drawCircle(
      center,
      glow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFBFDDF5).withValues(alpha: _full ? .28 : .18),
            const Color(0xFFBFDDF5).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: glow)),
    );
    final radius = math.min(size.width, size.height) * (_full ? .06 : .08);
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFFEAF5FF).withValues(alpha: .92),
    );
    canvas.drawCircle(
      center + Offset(radius * .55, -radius * .2),
      radius * .9,
      Paint()..color = _palette().$1.withValues(alpha: .92),
    );
  }

  void _sun(Canvas canvas, Size size, double t) {
    final center = Offset(size.width * .8, size.height * .16);
    final pulse = .5 + math.sin(t * math.pi * 2) * .08;
    final glowRadius = math.min(size.width, size.height) * (_full ? 1.1 : .95);
    canvas.drawCircle(
      center,
      glowRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFC96B).withValues(alpha: _full ? .55 : .38),
            const Color(0xFFFFC96B).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: glowRadius)),
    );
    final disc = math.min(size.width, size.height) * (_full ? .085 : .11);
    canvas.drawCircle(
      center,
      disc,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFF1C2),
            const Color(0xFFFFB640).withValues(alpha: pulse),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: disc)),
    );
    final ray = Paint()
      ..color = const Color(0xFFFFE0A3).withValues(alpha: _full ? .34 : .2)
      ..strokeWidth = _full ? 2.2 : 1.6
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4 + t * .2;
      canvas.drawLine(
        center + Offset(math.cos(angle), math.sin(angle)) * (disc * 1.45),
        center + Offset(math.cos(angle), math.sin(angle)) * (disc * 2.2),
        ray,
      );
    }
  }

  void _cloudBank(Canvas canvas, Size size, double t, int layers, double tone) {
    final light = const Color(0xFFF4F9FD);
    final shade = const Color(0xFF9DB2C4);
    final cloud = tokens.blendColor(light, const Color(0xFF2A445C));
    final underside = tokens.blendColor(shade, const Color(0xFF152B3E));
    for (var i = 0; i < layers; i++) {
      final phase = _hash(i, 5) * math.pi * 2;
      final speed = .35 + _hash(i, 11) * .55;
      final drift =
          math.sin(t * math.pi * 2 * speed + phase) * size.width * .16;
      final cy = size.height * (.1 + _hash(i, 17) * .32);
      final cx = size.width * (.18 + _hash(i, 23) * .8) + drift;
      final scale =
          (_full ? 1.0 : .72) * (.7 + _hash(i, 29) * .6) * (1 - i * .06);
      _cloud(
        canvas,
        Offset(cx, cy),
        size.width * .3 * scale,
        size.height * .12 * scale,
        cloud.withValues(alpha: (tokens.blend(.55, .42) * tone).clamp(0, 1)),
        underside.withValues(alpha: (tokens.blend(.3, .22) * tone).clamp(0, 1)),
      );
    }
  }

  void _cloud(
    Canvas canvas,
    Offset center,
    double width,
    double height,
    Color top,
    Color bottom,
  ) {
    final rect = Rect.fromCenter(center: center, width: width, height: height);
    final path = Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(center.dx - width * .3, center.dy),
          width: width * .62,
          height: height * 1.5,
        ),
      )
      ..addOval(
        Rect.fromCenter(
          center: Offset(center.dx + width * .05, center.dy - height * .32),
          width: width * .7,
          height: height * 1.85,
        ),
      )
      ..addOval(
        Rect.fromCenter(
          center: Offset(center.dx + width * .36, center.dy + height * .02),
          width: width * .58,
          height: height * 1.35,
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx + width * .02, center.dy + height * .34),
            width: width * 1.02,
            height: height * .9,
          ),
          Radius.circular(height * .45),
        ),
      );
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(rect.inflate(width * .2)),
    );
  }

  void _rain(Canvas canvas, Size size, double t, double intensity) {
    final count = ((_full ? 96 : 34) * intensity).round();
    for (var layer = 0; layer < 2; layer++) {
      final paint = Paint()
        ..color = tokens
            .blendColor(const Color(0xFF1E6FA8), const Color(0xFF9CEDFF))
            .withValues(alpha: tokens.blend(.34, .46) * (layer == 0 ? .72 : 1))
        ..strokeWidth = (layer == 0 ? 1.2 : 1.8)
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < count; i++) {
        final seed = i + layer * 97;
        final x = _hash(seed, 7) * (size.width + 60) - 30;
        final speed = .7 + _hash(seed, 13) * .9 + layer * .35;
        final y = ((_hash(seed, 29) + t * speed) % 1) * (size.height + 40) - 20;
        final length = (_full ? 16 : 11) + _hash(seed, 41) * (_full ? 22 : 12);
        canvas.drawLine(
          Offset(x, y),
          Offset(x - length * .38, y + length),
          paint,
        );
      }
    }
  }

  void _lightning(Canvas canvas, Size size, double t) {
    // One distant cloud-to-cloud flash every ~5.5s of the 24s cycle.
    final cycle = (t * 24) % 5.5;
    if (cycle > .55) return;
    final fade = 1 - (cycle / .55);
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(.18, -.5),
          radius: 1.1,
          colors: [
            Colors.white.withValues(alpha: .22 * fade),
            Colors.transparent,
          ],
        ).createShader(rect),
    );
    final boltWidth = size.width * .09;
    final top = Offset(size.width * .26, size.height * .16);
    final path = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(top.dx - boltWidth * .35, top.dy + boltWidth * .9)
      ..lineTo(top.dx + boltWidth * .1, top.dy + boltWidth * .85)
      ..lineTo(top.dx - boltWidth * .2, top.dy + boltWidth * 1.9)
      ..lineTo(top.dx + boltWidth * .55, top.dy + boltWidth * .75)
      ..lineTo(top.dx + boltWidth * .15, top.dy + boltWidth * .8)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = const Color(0xFFFFE9A8).withValues(alpha: .85 * fade),
    );
  }

  void _mist(Canvas canvas, Size size, double t) {
    final paint = Paint()
      ..color = tokens
          .blendColor(Colors.white, const Color(0xFFB6CEDD))
          .withValues(alpha: .16);
    for (var i = 0; i < 3; i++) {
      final y = size.height * (.46 + i * .15);
      final shift = math.sin(t * math.pi * 2 + i) * size.width * .05;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-size.width * .1 + shift, y, size.width * 1.2, 8),
          const Radius.circular(6),
        ),
        paint,
      );
    }
  }

  static double _hash(int a, int b) {
    var seed = (a + 1) * 374761393 + b * 668265263;
    seed = (seed ^ (seed >> 13)) * 1274126177;
    return ((seed ^ (seed >> 16)) & 0x7fffffff) / 0x7fffffff;
  }

  @override
  bool shouldRepaint(_SkyPainter oldDelegate) =>
      oldDelegate.atmosphere != atmosphere ||
      oldDelegate.tokens != tokens ||
      oldDelegate.intensity != intensity;
}
