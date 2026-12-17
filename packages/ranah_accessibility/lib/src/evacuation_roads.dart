part of 'evacuation_advisor.dart';

typedef _Target = ({String id, String name, LatLng point});

// OSRM road endpoints, not certified shelters. OSM contributors, ODbL.
const _marapi = <_Target>[
  (
    id: 'bukittinggi',
    name: 'Arah Bukittinggi (Luar KRB)',
    point: LatLng(-.303085, 100.370619),
  ),
  (
    id: 'aur',
    name: 'Arah Haji Burhan (Luar KRB)',
    point: LatLng(-.318899, 100.38156),
  ),
  (
    id: 'banuhampu',
    name: 'Arah Canduang-Koto Baru (Luar KRB)',
    point: LatLng(-.329969, 100.393752),
  ),
  (
    id: 'padangpanjang',
    name: 'Arah Padang Panjang (Luar KRB)',
    point: LatLng(-.466018, 100.404617),
  ),
  (
    id: 'baso',
    name: 'Arah Baso (Luar KRB)',
    point: LatLng(-.283301, 100.522125),
  ),
  (
    id: 'tarab',
    name: 'Arah Sungai Tarab (Luar KRB)',
    point: LatLng(-.402198, 100.552767),
  ),
  (
    id: 'southeast',
    name: 'Arah Batusangkar (Luar KRB)',
    point: LatLng(-.456395, 100.507830),
  ),
];

const _compass = [
  'Utara',
  'Timur Laut',
  'Timur',
  'Tenggara',
  'Selatan',
  'Barat Daya',
  'Barat',
  'Barat Laut',
];

String _compassLabel(double bearing) =>
    _compass[((((bearing % 360) + 360) % 360) / 45).round() % 8];

class _Road {
  _Road(
    this.target,
    this.points,
    this.km,
    this.minutes,
    this.corridor,
    this.offline,
    this.deeper, {
    this.access = const [],
    this.accessKm = 0,
    this.estimated = false,
  });
  final _Target target;
  final List<LatLng> points;
  final double km;
  final int minutes;
  final String? corridor;
  final bool offline, deeper, estimated;

  /// Pin to nearest road entry when the pin sits off-road.
  final List<LatLng> access;
  final double accessKm;

  int compare(_Road other) {
    if (deeper != other.deeper) return deeper ? 1 : -1;
    if ((corridor == null) != (other.corridor == null)) {
      return corridor == null ? 1 : -1;
    }
    return minutes.compareTo(other.minutes);
  }

  _Road withAccess(List<LatLng> connector, double km) => _Road(
    target,
    points,
    this.km,
    minutes,
    corridor,
    offline,
    deeper,
    access: connector,
    accessKm: km,
    estimated: estimated,
  );

  Map<String, Object?> get summary => {
    'id': target.id,
    'destination_name': target.name,
    'corridor_hint': corridor,
    'distance_km': double.parse(km.toStringAsFixed(2)),
    'duration_minutes': minutes,
    'exits_krb': true,
  };
}

bool _inside(LatLng p, List<_Polygon> polygons) =>
    polygons.any((z) => z.contains(p));

bool _inHazard(LatLng p, _Assessment a, List<_Polygon> polygons) =>
    _inside(p, polygons) ||
    (a.fallbackKm != null && _distance(p, a.summit) <= a.fallbackKm! * 1000);

double _pathKm(List<LatLng> points) {
  var meters = 0.0;
  for (var i = 1; i < points.length; i++) {
    meters += _distance(points[i - 1], points[i]);
  }
  return meters / 1000;
}

/// Distance from summit to the outermost KRB boundary along a bearing.
double? _boundaryExit(
  LatLng summit,
  List<_Polygon> own,
  double bearing, {
  double? radiusKm,
}) {
  if (own.isEmpty && radiusKm == null) return null;
  if (own.isEmpty) return radiusKm! * 1000;
  double? last;
  for (var meters = 0.0; meters <= 40000; meters += 100) {
    if (own.any((z) => z.contains(_distance.offset(summit, meters, bearing)))) {
      last = meters;
    }
  }
  return last;
}

_Road? _validateRoad(
  Map raw,
  _Target target,
  _Assessment a,
  List<_Polygon> polygons,
  LatLng entry, {
  bool offline = false,
}) {
  final points = _line(raw['geometry']['coordinates']);
  final originalKm = (raw['distance'] as num) / 1000;
  var km = originalKm;
  var minutes = ((raw['duration'] as num) / 60).ceil();
  // Reuse only a continuous suffix of a recorded road, never connect a distant pin.
  if (offline && points.length >= 3) {
    var nearest = 0;
    var total = 0.0, skipped = 0.0;
    for (var i = 1; i < points.length; i++) {
      total += _distance(points[i - 1], points[i]);
      if (_distance(a.origin, points[i]) <
          _distance(a.origin, points[nearest])) {
        nearest = i;
        skipped = total;
      }
    }
    if (nearest > 0 && total > 0) {
      points.removeRange(0, nearest);
      final remaining = 1 - skipped / total;
      km *= remaining;
      minutes = (raw['duration'] * remaining / 60).ceil();
    }
  }
  if (raw['geometry']['type'] != 'LineString' ||
      points.length < 3 ||
      points.any(
        (p) =>
            !p.latitude.isFinite ||
            !p.longitude.isFinite ||
            p.latitude.abs() > 90 ||
            p.longitude.abs() > 180,
      ) ||
      km < .01 ||
      km > 500 ||
      minutes < 1 ||
      minutes > 1440 ||
      _distance(entry, points.first) > (offline ? 100 : 300) ||
      _distance(target.point, points.last) > (a.key == 'marapi' ? 300 : 4000) ||
      !_inHazard(points.first, a, polygons) ||
      _inHazard(points.last, a, polygons)) {
    return null;
  }
  final startMeters = _distance(a.origin, a.summit);
  if (_distance(points.last, a.summit) <= startMeters) return null;
  final minimum = math.min(
    startMeters * .72,
    math.max(2500, startMeters - 1500),
  );
  final inner = polygons.where((z) => z.rank > (a.zone ?? 1)).toList();
  var deeper = false;
  var exited = false;
  for (var i = 1; i < points.length; i++) {
    final start = points[i - 1], end = points[i];
    final length = _distance(start, end);
    if (length > 5000) return null;
    final steps = (length / 15).ceil().clamp(1, 334);
    for (var j = 0; j <= steps; j++) {
      final t = j / steps;
      final p = LatLng(
        start.latitude + (end.latitude - start.latitude) * t,
        start.longitude + (end.longitude - start.longitude) * t,
      );
      if (_distance(p, a.summit) + .1 < minimum) return null;
      if (inner.any((z) => z.rank == 3 && z.contains(p))) return null;
      if (_inside(p, inner)) deeper = true;
      final inside = _inHazard(p, a, polygons);
      if (inside && exited) return null;
      if (!inside) exited = true;
    }
  }
  // Trim a long run beyond the boundary; the first safe road exit is the destination.
  if (!offline) {
    final exit = points.indexWhere((p) => !_inHazard(p, a, polygons));
    if (exit > 0) {
      var beyond = 0.0;
      for (var i = exit; i < points.length; i++) {
        beyond += _distance(points[i - 1], points[i]);
      }
      if (beyond > 3000) {
        var travelled = 0.0;
        for (var i = exit; i < points.length; i++) {
          travelled += _distance(points[i - 1], points[i]);
          if (travelled >= 2500) {
            points.removeRange(i + 1, points.length);
            break;
          }
        }
        km = _pathKm(points);
        minutes = math.max(
          1,
          (raw['duration'] * km / math.max(originalKm, .001) / 60).ceil(),
        );
      }
    }
  }
  final leg = raw['legs']?[0];
  final summary = leg?['summary']?.toString() ?? '';
  // OSRM driving does not expose highway tags. Prefer sustained numbered or Raya/Lintas segments.
  final majorMeters = (leg?['steps'] as List? ?? const [])
      .where(
        (step) =>
            RegExp(
              r'\b(?:raya|lintas)\b',
              caseSensitive: false,
            ).hasMatch('${step['name']}') ||
            RegExp(r'\d').hasMatch('${step['ref']}'),
      )
      .fold<double>(0, (sum, step) => sum + (step['distance'] as num));
  final corridor =
      (offline &&
              const {
                'aur',
                'banuhampu',
                'bukittinggi',
                'padangpanjang',
              }.contains(target.id)) ||
          summary.contains('Padang Panjang - Bukittinggi')
      ? 'Jalan Padang Panjang - Bukittinggi'
      : majorMeters >= km * 500
      ? 'Jalan utama'
      : null;
  return _Road(target, points, km, minutes, corridor, offline, deeper);
}

/// Nearest road entry. OSRM may throttle; the route's own snapped start is the fallback.
Future<({LatLng point, double meters})?> _snap(
  http.Client client,
  _Assessment a,
) async {
  final uri = Uri.https(
    'router.project-osrm.org',
    '/nearest/v1/driving/${a.origin.longitude},${a.origin.latitude}',
    {'number': '5'},
  );
  try {
    final response = await client.get(uri).timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) return null;
    final waypoints = jsonDecode(utf8.decode(response.bodyBytes))['waypoints'];
    ({LatLng point, double meters})? best;
    for (final raw in waypoints as List? ?? const []) {
      final location = raw['location'];
      if (location is! List || location.length < 2) continue;
      final point = LatLng(
        (location[1] as num).toDouble(),
        (location[0] as num).toDouble(),
      );
      if (_distance(point, a.summit) + .1 < _craterFloor(a)) continue;
      final meters = _distance(a.origin, point);
      if (best == null || meters < best.meters) {
        best = (point: point, meters: meters);
      }
    }
    return best;
  } catch (_) {
    return null;
  }
}

double _craterFloor(_Assessment a) {
  final start = _distance(a.origin, a.summit);
  return math.min(start * .72, math.max(2500, start - 1500));
}

Future<_Road?> _driving(
  http.Client client,
  _Assessment a,
  _Target target,
  List<_Polygon> polygons,
  LatLng entry,
  List<LatLng> access,
  double accessKm,
) async {
  final end = target.point;
  final uri = Uri.https(
    'router.project-osrm.org',
    '/route/v1/driving/${entry.longitude},${entry.latitude};${end.longitude},${end.latitude}',
    {
      'overview': 'full',
      'geometries': 'geojson',
      'alternatives': 'true',
      'steps': 'true',
    },
  );
  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      final response = await client
          .get(uri)
          .timeout(const Duration(seconds: 7));
      if (response.statusCode == 200) {
        final json = jsonDecode(utf8.decode(response.bodyBytes));
        var connector = access;
        var connectorKm = accessKm;
        if (connector.isEmpty) {
          final snapped = json['waypoints']?[0]?['location'];
          if (snapped is List && snapped.length >= 2) {
            final point = LatLng(
              (snapped[1] as num).toDouble(),
              (snapped[0] as num).toDouble(),
            );
            final meters = _distance(a.origin, point);
            if (meters > 60) {
              connector = [a.origin, point];
              connectorKm = meters / 1000;
            }
          }
        }
        final routes = <_Road>[
          for (final raw in json['routes'])
            if (_validateRoad(
                  raw,
                  target,
                  a,
                  polygons,
                  connector.isEmpty ? entry : connector.last,
                )
                case final road?)
              connector.isEmpty
                  ? road
                  : road.withAccess(connector, connectorKm),
        ]..sort((x, y) => x.compare(y));
        return routes.firstOrNull;
      }
      if (response.statusCode < 500 && response.statusCode != 429) return null;
      if (int.tryParse(response.headers['retry-after'] ?? '')
          case final seconds? when seconds > 2) {
        return null;
      }
    } catch (_) {
      // A transient network failure can recover on one delayed retry.
    }
    if (attempt == 0) await Future<void>.delayed(const Duration(seconds: 2));
  }
  return null;
}

List<_Target> _targets(_Assessment a, List<_Polygon> polygons) {
  final bearing = _distance.bearing(a.summit, a.origin);
  final targets = <_Target>[];
  if (a.key == 'marapi') targets.addAll(_marapi);
  final own = polygons.where((z) => z.key == a.key).toList();
  for (final delta in [0, 35, -35, 70, -70]) {
    final angle = (bearing + delta + 360) % 360;
    final exit = _boundaryExit(a.summit, own, angle, radiusKm: a.fallbackKm);
    // 2.1 km of safe buffer beyond the outer boundary.
    final radius = exit == null
        ? math.max(12000.0, a.km * 1000 + 4000)
        : exit + 2100;
    final point = _distance.offset(a.summit, radius, angle);
    if (_inHazard(point, a, polygons) ||
        _distance(point, a.summit) <= a.km * 1000) {
      continue;
    }
    if (targets.any((t) => _distance(t.point, point) < 1500)) continue;
    targets.add((
      id: 'exit${angle.round()}',
      name: 'Keluar KRB Arah ${_compassLabel(angle)}',
      point: point,
    ));
  }
  targets.removeWhere(
    (t) =>
        _inHazard(t.point, a, polygons) ||
        _distance(t.point, a.summit) <= a.km * 1000,
  );
  // Fetch the nearest exits first; final ranking still prefers travel time.
  targets.sort(
    (x, y) =>
        _distance(a.origin, x.point).compareTo(_distance(a.origin, y.point)),
  );
  return targets.take(4).toList();
}

Stream<List<_Road>> _candidates(
  http.Client client,
  _Assessment a,
  List<_Polygon> polygons,
) async* {
  final targets = _targets(a, polygons);
  final roads = <String, _Road>{};
  List<_Road> sorted() {
    final ordered = roads.values.toList()..sort((x, y) => x.compare(y));
    return ordered
        .where((r) => r.deeper == ordered.first.deeper)
        .take(3)
        .toList();
  }

  if (a.key == 'marapi') {
    for (final file in ['marapi_driving', 'marapi_alternatives']) {
      try {
        final raw = jsonDecode(
          await rootBundle.loadString('$_assets/$file.json'),
        );
        final Map data = file == 'marapi_driving' ? {'bukittinggi': raw} : raw;
        for (final t in _marapi.where((t) => data.containsKey(t.id))) {
          var road = _validateRoad(
            data[t.id],
            t,
            a,
            polygons,
            a.origin,
            offline: true,
          );
          if (road == null) continue;
          final meters = _distance(a.origin, road.points.first);
          if (meters > 60) {
            road = road.withAccess([
              a.origin,
              road.points.first,
            ], meters / 1000);
          }
          roads[t.id] = road;
        }
      } catch (_) {
        // OSRM remains available if a bundled route cannot be read.
      }
    }
    if (roads.isNotEmpty) yield sorted();
  }
  final snap = await _snap(client, a);
  final offRoad = snap != null && snap.meters > 60;
  final entry = offRoad ? snap.point : a.origin;
  final access = offRoad ? [a.origin, snap.point] : const <LatLng>[];
  final accessKm = offRoad ? snap.meters / 1000 : 0.0;
  final live = await Future.wait([
    for (final t in targets)
      _driving(client, a, t, polygons, entry, access, accessKm),
  ]);
  if (live.nonNulls.isEmpty) {
    // No drivable road: show the honest outward exit direction, never a fake route.
    if (targets.isNotEmpty && roads.isEmpty) {
      final target = targets.first;
      final km = _distance(a.origin, target.point) / 1000;
      yield [
        _Road(
          target,
          [a.origin, target.point],
          km,
          math.max(1, (km * 2).ceil()),
          null,
          false,
          false,
          estimated: true,
        ),
      ];
    }
    return;
  }
  for (final road in live.nonNulls) {
    roads[road.target.id] = road;
  }
  yield sorted();
}

class EvacuationRoadLayer extends StatefulWidget {
  const EvacuationRoadLayer({
    required this.advisor,
    this.krbKey,
    this.simulatedPosition,
    super.key,
  });
  final RanahEvacuationAdvisorService advisor;
  final String? krbKey;
  final LatLng? simulatedPosition;
  @override
  State<EvacuationRoadLayer> createState() => _EvacuationRoadLayerState();
}

class _EvacuationRoadLayerState extends State<EvacuationRoadLayer> {
  int _focused = -1;
  bool _framed = false;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.advisor,
    builder: (context, _) {
      final advisor = widget.advisor,
          road = advisor._selected,
          position = widget.simulatedPosition;
      final assessment = advisor._assessment;
      final key =
          assessment?.key ??
          widget.krbKey ??
          (position != null ? 'marapi' : null);
      final tokens = context.ranah;
      if (road != null && _focused != advisor._focus) {
        _focused = advisor._focus;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && advisor._selected == road) {
            MapController.of(context).fitCamera(
              CameraFit.coordinates(
                coordinates: [assessment!.origin, ...road.points],
                padding: const EdgeInsets.all(36),
              ),
            );
          }
        });
      }
      final radiusKm = assessment?.fallbackKm;
      return Stack(
        children: [
          if (key != null)
            FutureBuilder(
              future: _polygons,
              builder: (context, snapshot) {
                final zones = (snapshot.data ?? const <_Polygon>[]).where(
                  (z) => z.key == key,
                );
                if (!_framed &&
                    position == RanahSimulationController.start &&
                    zones.isNotEmpty &&
                    road == null) {
                  _framed = true;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted ||
                        advisor._selected != null ||
                        widget.simulatedPosition != position) {
                      return;
                    }
                    MapController.of(context).fitCamera(
                      CameraFit.coordinates(
                        coordinates: [
                          position!,
                          for (final z in zones) ...[
                            z.bounds.southWest,
                            z.bounds.northEast,
                          ],
                        ],
                        padding: const EdgeInsets.all(20),
                      ),
                    );
                  });
                }
                return PolygonLayer(
                  polygons: [
                    for (final z in zones)
                      Polygon(
                        points: z.rings.first,
                        holePointsList: z.rings.skip(1).toList(),
                        color: ranahKrbColors[z.rank]!.withAlpha(0x55),
                        borderColor: ranahKrbColors[z.rank]!,
                        borderStrokeWidth: 1,
                      ),
                  ],
                );
              },
            ),
          if (radiusKm != null && assessment != null) ...[
            CircleLayer(
              circles: [
                CircleMarker(
                  point: assessment.summit,
                  radius: radiusKm * 1000,
                  useRadiusInMeter: true,
                  color: tokens.warningText.withValues(alpha: .05),
                  borderColor: Colors.transparent,
                ),
              ],
            ),
            PolylineLayer(
              simplificationTolerance: 0,
              polylines: [
                for (final dash in _dashedRing(
                  assessment.summit,
                  radiusKm * 1000,
                ))
                  Polyline(
                    points: dash,
                    color: tokens.warningText.withValues(alpha: .85),
                    strokeWidth: 2,
                  ),
              ],
            ),
          ],
          if (road != null)
            RanahAnimatedEvacuationRouteLayer(
              points: road.points,
              access: road.access,
              destination: road.target.name,
              estimated: road.estimated,
            ),
          MarkerLayer(
            markers: [
              if (position != null)
                Marker(
                  point: position,
                  child: Tooltip(
                    message: 'Posisi Anda (Simulasi)',
                    child: Icon(Icons.my_location, color: tokens.accent),
                  ),
                ),
              if (radiusKm != null && assessment != null)
                Marker(
                  point: assessment.summit,
                  alignment: Alignment.topCenter,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: tokens.warningText),
                    ),
                    child: Text(
                      'Zona Radius Rekomendasi PVMBG (±${radiusKm.toStringAsFixed(1).replaceFirst('.', ',')} km · Poligon KRB BIG belum tersedia)',
                      style: TextStyle(color: tokens.warningText, fontSize: 11),
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}

/// Dashed boundary ring around an estimated PVMBG exclusion radius, not a BIG polygon.
List<List<LatLng>> _dashedRing(LatLng center, double meters) => [
  for (var angle = 0.0; angle < 360; angle += 6)
    [
      _distance.offset(center, meters, angle),
      _distance.offset(center, meters, angle + 3),
    ],
];
