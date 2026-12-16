import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'global_simulation.dart';
import 'ranah_theme_system.dart';

const _assets = 'packages/ranah_accessibility/assets/geojson';
const _summit = LatLng(-.381, 100.473);
const _targets = {
  'Bukittinggi': LatLng(-.303085, 100.370619),
  'Padang Panjang': LatLng(-.46, 100.399),
  'Batusangkar': LatLng(-.454, 100.596),
};
List<LatLng> _line(List raw) => [
  for (final pair in raw)
    LatLng((pair[1] as num).toDouble(), (pair[0] as num).toDouble()),
];
typedef _Zone = List<List<LatLng>>;
typedef _Road = ({
  List<LatLng> points,
  double meters,
  double seconds,
  String name,
  bool offline,
});
Future<List<_Zone>> _loadZones() async {
  final data = jsonDecode(
    await rootBundle.loadString('$_assets/ranah_krb_big_terverifikasi.geojson'),
  );
  return [
    for (final f in data['features'])
      if (f['properties']['namobj'] == 'MARAPI')
        for (final polygon
            in f['geometry']['type'] == 'MultiPolygon'
                ? f['geometry']['coordinates']
                : [f['geometry']['coordinates']])
          [for (final ring in polygon) _line(ring)],
  ];
}

bool _inRing(LatLng p, List<LatLng> ring) {
  var inside = false;
  for (int i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final a = ring[i], b = ring[j];
    if ((a.latitude > p.latitude) != (b.latitude > p.latitude) &&
        p.longitude <
            (b.longitude - a.longitude) *
                    (p.latitude - a.latitude) /
                    (b.latitude - a.latitude) +
                a.longitude)
      inside = !inside;
  }
  return inside;
}

bool _inside(LatLng p, List<_Zone> zones) => zones.any(
  (z) => _inRing(p, z.first) && !z.skip(1).any((hole) => _inRing(p, hole)),
);
final _distance = Distance();
_Road? _validated(
  Map raw,
  String name,
  LatLng origin,
  List<_Zone> zones,
  bool offline,
) {
  final points = _line(raw['geometry']['coordinates']);
  if (points.length < 3 ||
      _distance(origin, points.first) > 80 ||
      _distance(_targets[name]!, points.last) > 150 ||
      _inside(points.last, zones))
    return null;
  final minimum = _distance(origin, _summit) - 5;
  var exited = false;
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1], b = points[i];
    final steps = (_distance(a, b) / 25).ceil().clamp(1, 1000);
    for (var j = 1; j <= steps; j++) {
      final t = j / steps,
          p = LatLng(
            a.latitude + (b.latitude - a.latitude) * t,
            a.longitude + (b.longitude - a.longitude) * t,
          );
      if (_distance(p, _summit) < minimum) return null;
      final inside = _inside(p, zones);
      if (inside && exited) return null;
      if (!inside) exited = true;
    }
  }
  return (
    points: points,
    meters: (raw['distance'] as num).toDouble(),
    seconds: (raw['duration'] as num).toDouble(),
    name: name,
    offline: offline,
  );
}

class SimulationRoadLayer extends StatefulWidget {
  const SimulationRoadLayer({required this.controller, super.key});
  final RanahSimulationController controller;
  @override
  State<SimulationRoadLayer> createState() => _RoadState();
}

class _RoadState extends State<SimulationRoadLayer> {
  static final _polygons = _loadZones();
  List<_Zone> zones = [];
  _Road? road;
  LatLng? origin;
  String note = 'Memeriksa KRB Marapi…';
  http.Client? client;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SimulationRoadLayer old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final p = widget.controller.simulatedUserPosition;
    if (origin == p) return;
    origin = p;
    client?.close();
    road = null;
    note = 'Memeriksa rute jalan…';
    _load(p);
  }

  bool current(LatLng p) =>
      mounted && widget.controller.isActive && origin == p;
  Future<void> _load(LatLng p) async {
    final request = http.Client();
    client = request;
    try {
      final polygons = await _polygons;
      if (!current(p)) return;
      setState(() => zones = polygons);
      if (!_inside(p, zones)) {
        setState(
          () => note = 'Di luar KRB Marapi · Ketuk titik di dalam poligon',
        );
        return;
      }
      if (p == RanahSimulationController.start) {
        final fallback = jsonDecode(
          await rootBundle.loadString('$_assets/marapi_driving.json'),
        );
        if (!current(p)) return;
        setState(
          () => road = _validated(fallback, 'Bukittinggi', p, zones, true),
        );
        if (road != null) _focus();
      }
      final routes = await Future.wait([
        for (final entry in _targets.entries)
          if (!_inside(entry.value, zones)) _request(request, p, entry),
      ]);
      if (!current(p)) return;
      final valid = routes.expand((r) => r).toList()
        ..sort((a, b) => a.seconds.compareTo(b.seconds));
      setState(() {
        if (valid.isNotEmpty) road = valid.first;
        note = 'Rute jalan belum tersedia dari titik ini';
      });
      if (valid.isNotEmpty) _focus();
    } catch (_) {
      if (current(p)) setState(() => note = 'Rute jalan belum tersedia');
    } finally {
      request.close();
    }
  }

  Future<List<_Road>> _request(
    http.Client request,
    LatLng p,
    MapEntry<String, LatLng> target,
  ) async {
    final end = target.value;
    final url = Uri.https(
      'router.project-osrm.org',
      '/route/v1/driving/${p.longitude},${p.latitude};${end.longitude},${end.latitude}',
      {'overview': 'full', 'geometries': 'geojson', 'alternatives': 'true'},
    );
    try {
      final response = await request
          .get(url)
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200 || !current(p)) return [];
      final json = jsonDecode(response.body);
      return [
        for (final r in json['routes'])
          if (_validated(r, target.key, p, zones, false) case final route?)
            route,
      ];
    } catch (_) {
      return [];
    }
  }

  void _focus() {
    final r = road;
    if (r != null)
      MapController.of(context).fitCamera(
        CameraFit.coordinates(
          coordinates: [_summit, ...r.points],
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 72),
        ),
      );
  }

  @override
  void dispose() {
    client?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = road;
    final tokens = context.ranah;
    return Stack(
      children: [
        PolygonLayer(
          polygons: [
            for (final z in zones)
              Polygon(
                points: z.first,
                holePointsList: z.skip(1).toList(),
                color: tokens.eruption.withValues(alpha: .12),
                borderColor: tokens.eruption,
                borderStrokeWidth: 1,
              ),
          ],
        ),
        if (r != null)
          PolylineLayer(
            polylines: [
              Polyline(
                points: r.points,
                color: tokens.safe,
                strokeWidth: 5,
                borderColor: Colors.black87,
                borderStrokeWidth: 1.5,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            Marker(
              point: widget.controller.simulatedUserPosition,
              child: Tooltip(
                message: 'Posisi Anda (Simulasi)',
                child: Icon(Icons.my_location, color: tokens.accent),
              ),
            ),
            if (r != null)
              Marker(
                point: r.points.last,
                child: Tooltip(
                  message: 'Tujuan latihan · ${r.name}',
                  child: Icon(Icons.shield, color: tokens.safe),
                ),
              ),
          ],
        ),
        Positioned(
          bottom: 22,
          left: 8,
          right: 8,
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Material(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(12),
              child: TextButton(
                onPressed: r == null ? null : _focus,
                child: Text(
                  r == null
                      ? note
                      : '${r.offline ? 'Rute Estimasi Jalur Utama' : 'Fokus Rute'} · ${r.name} · ${(r.meters / 1000).toStringAsFixed(1)} km · ${(r.seconds / 60).ceil()} mnt',
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
