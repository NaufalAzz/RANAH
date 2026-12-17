part of 'evacuation_advisor.dart';

/// Zero-blur glow route. One controller drives only this overlay.
class RanahAnimatedEvacuationRouteLayer extends StatefulWidget {
  const RanahAnimatedEvacuationRouteLayer({
    required this.points,
    this.access = const [],
    this.destination,
    this.estimated = false,
    super.key,
  });
  final List<LatLng> points;
  final List<LatLng> access;
  final String? destination;

  /// No drivable road: draw an honest dashed outward estimate, never a glow route.
  final bool estimated;
  @override
  State<RanahAnimatedEvacuationRouteLayer> createState() =>
      _RanahAnimatedEvacuationRouteLayerState();
}

class _RanahAnimatedEvacuationRouteLayerState
    extends State<RanahAnimatedEvacuationRouteLayer>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late List<double> _lengths = _measure(widget.points);

  static List<double> _measure(List<LatLng> points) {
    final lengths = <double>[0];
    for (var i = 1; i < points.length; i++) {
      lengths.add(lengths.last + _distance(points[i - 1], points[i]));
    }
    return lengths;
  }

  @override
  void didUpdateWidget(covariant RanahAnimatedEvacuationRouteLayer old) {
    super.didUpdateWidget(old);
    if (old.points != widget.points) {
      _lengths = _measure(widget.points);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Sub-polyline between two fractions of the travelled distance.
  List<LatLng> _slice(double from, double to) {
    final total = _lengths.last;
    if (total <= 0) return const [];
    final start = from.clamp(0.0, 1.0) * total,
        end = to.clamp(0.0, 1.0) * total;
    final result = <LatLng>[];
    for (var i = 0; i < widget.points.length; i++) {
      final at = _lengths[i];
      if (at < start) continue;
      if (at > end) {
        result.add(
          _lerp(
            i - 1,
            i,
            (end - _lengths[i - 1]) /
                math.max(_lengths[i] - _lengths[i - 1], 1e-9),
          ),
        );
        break;
      }
      if (result.isEmpty && i > 0) {
        result.add(
          _lerp(
            i - 1,
            i,
            (start - _lengths[i - 1]) /
                math.max(_lengths[i] - _lengths[i - 1], 1e-9),
          ),
        );
      }
      result.add(widget.points[i]);
    }
    return result.length < 2 ? const [] : result;
  }

  LatLng _lerp(int a, int b, double t) {
    final p = widget.points[a], q = widget.points[b];
    return LatLng(
      p.latitude + (q.latitude - p.latitude) * t,
      p.longitude + (q.longitude - p.longitude) * t,
    );
  }

  /// Marching dashes, phase in 0..1 of one dash cycle.
  List<List<LatLng>> _dashes(double phase, [List<LatLng>? source]) {
    const dash = 45.0, gap = 35.0, cycle = dash + gap;
    final points = source ?? widget.access;
    if (points.length < 2) return const [];
    final total = _distance(points.first, points.last);
    final shift = phase * cycle;
    final dashes = <List<LatLng>>[];
    for (var at = -shift; at < total; at += cycle) {
      final from = at.clamp(0.0, total), to = (at + dash).clamp(0.0, total);
      if (to <= 0 || from >= total || to - from < 1) continue;
      final segment = <LatLng>[];
      for (var i = 1; i < points.length; i++) {
        final legStart = _distance(points.first, points[i - 1]);
        final legEnd = _distance(points.first, points[i]);
        if (legEnd < from) continue;
        if (legStart > to) break;
        if (segment.isEmpty) segment.add(_along(points, legStart, from));
        segment.add(_along(points, legStart, math.min(legEnd, to)));
      }
      if (segment.length >= 2) dashes.add(segment);
    }
    return dashes;
  }

  LatLng _along(List<LatLng> points, double legStart, double at) {
    var travelled = legStart;
    for (var i = 1; i < points.length; i++) {
      final length = _distance(points[i - 1], points[i]);
      if (travelled + length >= at) {
        final t = (at - travelled) / math.max(length, 1e-9);
        return LatLng(
          points[i - 1].latitude +
              (points[i].latitude - points[i - 1].latitude) * t,
          points[i - 1].longitude +
              (points[i].longitude - points[i - 1].longitude) * t,
        );
      }
      travelled += length;
    }
    return points.last;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final core = tokens.safe;
    final glow = Color.lerp(tokens.safe, tokens.accent, .45) ?? tokens.safe;
    final destination = widget.points.last;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final phase = reduce ? 0.0 : _controller.value;
        final flow = <List<LatLng>>[
          if (!reduce) ...[
            for (final offset in const [0.0, 0.5])
              _slice(phase + offset, phase + offset + .16),
          ],
        ];
        return Stack(
          children: [
            PolylineLayer(
              simplificationTolerance: 0,
              polylines: [
                if (!widget.estimated) ...[
                  Polyline(
                    points: widget.points,
                    color: glow.withValues(alpha: .18),
                    strokeWidth: 15,
                  ),
                  Polyline(
                    points: widget.points,
                    color: glow.withValues(alpha: .34),
                    strokeWidth: 9.5,
                  ),
                  Polyline(
                    points: widget.points,
                    color: tokens.surface.withValues(alpha: .75),
                    strokeWidth: 6.8,
                  ),
                  Polyline(
                    points: widget.points,
                    color: core,
                    strokeWidth: 4.2,
                  ),
                ],
                for (final pulse in flow)
                  Polyline(
                    points: pulse,
                    color: Colors.white.withValues(alpha: .85),
                    strokeWidth: 3.2,
                  ),
              ],
            ),
            if (widget.estimated)
              PolylineLayer(
                simplificationTolerance: 0,
                polylines: [
                  for (final dash in _dashes(phase, widget.points))
                    Polyline(
                      points: dash,
                      color: const Color(0xFFF59E0B),
                      strokeWidth: 4,
                      borderColor: Colors.black54,
                      borderStrokeWidth: 1,
                    ),
                ],
              ),
            if (widget.access.length >= 2)
              PolylineLayer(
                simplificationTolerance: 0,
                polylines: [
                  for (final dash in _dashes(phase))
                    Polyline(
                      points: dash,
                      color: const Color(0xFFF59E0B),
                      strokeWidth: 4,
                      borderColor: Colors.black54,
                      borderStrokeWidth: 1,
                    ),
                ],
              ),
            CircleLayer(
              circles: [
                CircleMarker(
                  point: destination,
                  radius: reduce ? 60 : 40 + 80 * (1 - (phase * 2 % 1)),
                  useRadiusInMeter: true,
                  color: core.withValues(
                    alpha: reduce ? .18 : .28 * (1 - (phase * 2 % 1)),
                  ),
                  borderColor: core.withValues(alpha: .55),
                  borderStrokeWidth: 2,
                ),
              ],
            ),
            MarkerLayer(
              markers: [
                if (widget.access.length >= 2)
                  Marker(
                    point: widget.access.last,
                    child: Icon(
                      Icons.adjust,
                      color: const Color(0xFFF59E0B),
                      size: 18,
                    ),
                  ),
                Marker(
                  point: destination,
                  alignment: Alignment.topCenter,
                  child: Tooltip(
                    message:
                        'Titik Kumpul Aman · ${widget.destination ?? 'Luar KRB'}',
                    child: Icon(Icons.shield, color: core, size: 30),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
