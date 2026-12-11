part of 'ranah_theme_system.dart';

/// Wraps the navigator in MaterialApp.builder. The MaterialApp theme must
/// resolve instantly so this host alone controls how theme changes are drawn.
class RanahThemeTransitionHost extends StatefulWidget {
  const RanahThemeTransitionHost({
    required this.controller,
    required this.child,
    super.key,
  });

  final RanahThemeController controller;
  final Widget child;

  @override
  State<RanahThemeTransitionHost> createState() =>
      _RanahThemeTransitionHostState();
}

class _RanahThemeTransitionHostState extends State<RanahThemeTransitionHost>
    with SingleTickerProviderStateMixin {
  // Long enough to read as a wave of light, even-paced so it never finishes
  // in a blink: fast open, calm glide across the rest of the screen.
  static const _curve = Cubic(.34, .04, .16, 1);
  static const _feather = 120.0;
  final _frameKey = GlobalKey();
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..addStatusListener(_onStatus);

  ui.Image? _snapshot;
  ThemeData? _snapshotTheme;
  ThemeData? _fallbackStart;
  Offset _origin = Offset.zero;
  ThemeMode? _target;
  Size? _viewport;
  double? _devicePixelRatio;
  bool _reducedMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final viewport = MediaQuery.sizeOf(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_snapshot != null &&
        (reduced ||
            viewport != _viewport ||
            ratio != _devicePixelRatio ||
            widget.controller.mode != _target)) {
      _clearReveal();
    }
    _viewport = viewport;
    _devicePixelRatio = ratio;
    _reducedMotion = reduced;
  }

  void _reveal(ThemeMode next, Offset? globalOrigin) {
    ui.Image? frame;
    final boundary = _frameKey.currentContext?.findRenderObject();
    if (!_reducedMotion &&
        boundary is RenderRepaintBoundary &&
        boundary.hasSize &&
        !boundary.size.isEmpty) {
      final center = globalOrigin == null
          ? Offset(boundary.size.width, 0)
          : boundary.globalToLocal(globalOrigin);
      _origin = center.isFinite ? center : Offset(boundary.size.width, 0);
      try {
        // Capture the painted layer synchronously before changing the theme.
        // The boundary includes any previous reveal, so reversal starts there.
        frame = boundary.toImageSync(
          pixelRatio: math.min(_devicePixelRatio!, kIsWeb ? 1.5 : 2.0),
        );
      } catch (_) {
        // AnimatedTheme handles unavailable or unsupported snapshots.
      }
    }

    setState(() {
      _clearReveal();
      _fallbackStart = null;
      _snapshot = frame;
      _target = frame == null ? null : next;
      _snapshotTheme = frame == null ? null : Theme.of(context);
    });
    widget.controller.setMode(next);
    if (frame != null) _animation.forward(from: 0);
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) setState(_clearReveal);
  }

  void _onRasterFailure(ui.Image image) {
    // Native rasterization can report failure only when the image is painted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_snapshot, image)) return;
      setState(() {
        _fallbackStart = _snapshotTheme;
        _clearReveal();
      });
    });
  }

  void _clearReveal() {
    _animation.stop();
    _snapshot?.dispose();
    _snapshot = null;
    _target = null;
    _snapshotTheme = null;
  }

  @override
  void dispose() {
    _clearReveal();
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snapshot = _snapshot;
    final tokens = context.ranah;
    final fallbackStart = _fallbackStart;
    if (fallbackStart != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !identical(_fallbackStart, fallbackStart)) return;
        setState(() => _fallbackStart = null);
      });
    }
    return _ThemeTransitionScope(
      state: this,
      child: AnimatedTheme(
        data: _reducedMotion ? theme : fallbackStart ?? theme,
        duration: _reducedMotion || snapshot != null || fallbackStart != null
            ? Duration.zero
            : const Duration(milliseconds: 380),
        curve: Curves.easeInOutCubic,
        child: RepaintBoundary(
          key: _frameKey,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(child: widget.child),
              if (snapshot != null)
                IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      foregroundPainter: _RevealRim(
                        _animation,
                        _origin,
                        tokens.blendColor(
                          const Color(0xFF0B1622),
                          Colors.white,
                        ),
                      ),
                      child: ClipPath(
                        clipper: _RevealClipper(_animation, _origin),
                        child: CustomPaint(
                          painter: _SnapshotPainter(snapshot, _onRasterFailure),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static double _radius(Animation<double> animation, Offset origin, Size size) {
    final dx = math.max(origin.dx.abs(), (size.width - origin.dx).abs());
    final dy = math.max(origin.dy.abs(), (size.height - origin.dy).abs());
    final farthest = math.sqrt(dx * dx + dy * dy);
    assert(
      farthest >= (size.bottomRight(Offset.zero) - origin).distance - 1e-9,
    );
    return _curve.transform(animation.value) * farthest;
  }
}

class _SnapshotPainter extends CustomPainter {
  _SnapshotPainter(this.image, this.onFailure);

  final ui.Image image;
  final ValueChanged<ui.Image> onFailure;
  bool _failed = false;

  @override
  void paint(Canvas canvas, Size size) {
    if (_failed) return;
    try {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.low,
      );
    } on ui.PictureRasterizationException {
      _failed = true;
      onFailure(image);
    }
  }

  @override
  bool shouldRepaint(_SnapshotPainter oldDelegate) =>
      image != oldDelegate.image;
}

class _ThemeTransitionScope extends InheritedWidget {
  const _ThemeTransitionScope({required this.state, required super.child});

  final _RanahThemeTransitionHostState state;

  @override
  bool updateShouldNotify(_ThemeTransitionScope oldWidget) => false;
}

class _RevealClipper extends CustomClipper<Path> {
  _RevealClipper(this.animation, this.origin) : super(reclip: animation);

  final Animation<double> animation;
  final Offset origin;

  @override
  Path getClip(Size size) {
    final radius = _RanahThemeTransitionHostState._radius(
      animation,
      origin,
      size,
    );
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(Rect.fromCircle(center: origin, radius: radius));
  }

  @override
  bool shouldReclip(_RevealClipper oldClipper) => origin != oldClipper.origin;
}

class _RevealRim extends CustomPainter {
  _RevealRim(this.animation, this.origin, this.tint)
    : super(repaint: animation);

  final Animation<double> animation;
  final Offset origin;
  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = _RanahThemeTransitionHostState._radius(
      animation,
      origin,
      size,
    );
    if (radius <= 0 || animation.value >= 1) return;
    const half = _RanahThemeTransitionHostState._feather / 2;
    final outer = radius + half;
    final inner = math.max(0.0, radius - half);
    final strength = math.min(radius / half, 1.0) * (1 - animation.value);
    final clear = tint.withValues(alpha: 0);
    final paint = Paint()
      ..shader = ui.Gradient.radial(
        origin,
        outer,
        [
          clear,
          tint.withValues(alpha: .05 * strength),
          tint.withValues(alpha: .14 * strength),
          clear,
        ],
        [inner / outer, ((inner + radius) / 2) / outer, radius / outer, 1],
      );
    canvas.drawCircle(origin, outer, paint);
  }

  @override
  bool shouldRepaint(_RevealRim oldDelegate) =>
      origin != oldDelegate.origin || tint != oldDelegate.tint;
}
