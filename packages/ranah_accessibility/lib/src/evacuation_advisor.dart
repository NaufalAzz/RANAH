import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';
import 'ranah_map_location.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'eruption_assessment.dart';
import 'global_simulation.dart';
import 'ranah_glass_bento_card.dart';
import 'ranah_theme_system.dart';
import 'ranah_weather.dart';
import 'volcano_reference.dart';

part 'animated_evacuation_route.dart';
part 'evacuation_roads.dart';
part 'evacuation_panel.dart';
part 'google_maps_launcher.dart';

const _assets = 'packages/ranah_accessibility/assets/geojson';
const _distance = Distance(roundResult: false);
const _levels = [
  'Status belum tersedia',
  'Level I (Normal)',
  'Level II (Waspada)',
  'Level III (Siaga)',
  'Level IV (Awas)',
];
const _zones = ['', 'KRB I', 'KRB II', 'KRB III'];
const ranahKrbColors = <int, Color>{
  1: Color(0xFF39A9DB),
  2: Color(0xFF9566D9),
  3: Color(0xFFE85D9E),
};

List<LatLng> _line(List raw) => [
  for (final pair in raw)
    LatLng((pair[1] as num).toDouble(), (pair[0] as num).toDouble()),
];

class _Polygon {
  _Polygon(this.key, this.rank, this.rings)
    : bounds = LatLngBounds.fromPoints(rings.first);
  final String key;
  final int rank;
  final List<List<LatLng>> rings;
  final LatLngBounds bounds;

  bool contains(LatLng p) {
    if (!bounds.contains(p)) return false;
    var inside = false;
    for (final ring in rings) {
      for (int i = 0, j = ring.length - 1; i < ring.length; j = i++) {
        final a = ring[i], b = ring[j];
        final cross =
            (b.longitude - a.longitude) * (p.latitude - a.latitude) -
            (b.latitude - a.latitude) * (p.longitude - a.longitude);
        if (cross.abs() < 1e-14 &&
            (p.latitude - a.latitude) * (p.latitude - b.latitude) <= 0 &&
            (p.longitude - a.longitude) * (p.longitude - b.longitude) <= 0)
          return true;
        if ((a.latitude > p.latitude) != (b.latitude > p.latitude) &&
            (cross > 0) == (b.latitude > a.latitude))
          inside = !inside;
      }
    }
    return inside;
  }
}

Future<List<_Polygon>> _loadPolygons() async {
  final json = jsonDecode(
    await rootBundle.loadString('$_assets/ranah_krb_big_terverifikasi.geojson'),
  );
  final polygons = <_Polygon>[];
  for (final feature in json['features']) {
    final properties = feature['properties'], geometry = feature['geometry'];
    final key = normalizeVolcanoName(properties['database_volcano_name']);
    final coordinates = geometry['coordinates'];
    for (final polygon
        in geometry['type'] == 'MultiPolygon' ? coordinates : [coordinates]) {
      polygons.add(
        _Polygon(key, properties['indga'], [
          for (final ring in polygon) _line(ring),
        ]),
      );
    }
  }
  if (polygons.isEmpty) throw const FormatException('KRB tidak tersedia');
  return polygons;
}

final _polygons = _loadPolygons();

typedef RanahVolcanoStatus = ({String? status, String? recommendation});

class _Assessment {
  _Assessment(this.origin, this.simulated, List<_Polygon> polygons)
    : _polygons = polygons {
    final matches = polygons.where((z) => z.contains(origin)).toList()
      ..sort((a, b) => b.rank.compareTo(a.rank));
    final nearest = volcanoReferences.entries.reduce(
      (a, b) =>
          _distance(origin, _point(a.value)) <=
              _distance(origin, _point(b.value))
          ? a
          : b,
    );
    key = matches.firstOrNull?.key ?? nearest.key;
    volcano = volcanoReferences[key]!;
    summit = _point(volcano);
    km = _distance(origin, summit) / 1000;
    zone = matches.firstOrNull?.rank;
    covered = polygons.any((z) => z.key == key);
    if (simulated && key == 'marapi') level = 4;
  }
  static LatLng _point(VolcanoReference v) => LatLng(v.latitude, v.longitude);
  final LatLng origin;
  final bool simulated;
  final List<_Polygon> _polygons;

  /// Official MAGMA recommendation radius when parsed; else level baseline.
  double? radiusKm;
  late final String key;
  late final VolcanoReference volcano;
  late final LatLng summit;
  late final double km;
  late final int? zone;
  late final bool covered;
  int? level;
  bool get inside => zone != null || fallbackKm != null;
  bool get needsRoad => inside && (level ?? 0) >= 2;
  bool get urgent => inside && (level ?? 0) >= 3;

  /// PVMBG radius circle, only when no BIG polygon exists for this volcano.
  double? get fallbackKm {
    if (covered || (level ?? 0) < 2) return null;
    final radius = radiusKm ?? _pvmbgBaseline[level ?? 0];
    return radius != null && km <= radius ? radius : null;
  }

  bool covers(LatLng p) =>
      _polygons.any((z) => z.contains(p)) ||
      (fallbackKm != null && _distance(p, summit) <= fallbackKm! * 1000);
}

const _pvmbgBaseline = <int, double>{2: 3, 3: 4.5, 4: 6};

/// Longest exclusion radius in a MAGMA recommendation text, if stated.
double? parsePvmbgRadius(String? text) {
  if (text == null) return null;
  final values = [
    for (final match in RegExp(
      r'radius\s+(\d+(?:[.,]\d+)?)\s*km',
      caseSensitive: false,
    ).allMatches(text))
      double.tryParse(match.group(1)!.replaceFirst(',', '.')),
  ].nonNulls;
  return values.isEmpty ? null : values.reduce(math.max);
}

class _Guidance {
  const _Guidance(
    this.summary,
    this.steps,
    this.note, {
    this.id,
    this.reason,
    this.model,
  });
  final String summary, note;
  final List<String> steps;
  final String? id, reason, model;

  factory _Guidance.local(_Assessment? a) => _Guidance(
    a == null || (!a.covered && a.fallbackKm == null)
        ? 'Cakupan KRB belum tersedia. Konfirmasi zona dengan BPBD.'
        : a.urgent
        ? 'Segera ikuti arahan evakuasi petugas. Jangan menunggu hasil rute.'
        : a.inside
        ? 'Kenali jalur keluar KRB bersama keluarga.'
        : 'Waspadai hujan abu meski di luar KRB yang dipetakan.',
    [
      if (a?.inside == true)
        'Jauhi lembah dan alur sungai yang berhulu di gunung.'
      else
        'Saat hujan abu, berlindung di dalam bangunan dan tutup jendela.',
      'Gunakan masker dan pelindung mata saat terpapar abu.',
      'Siapkan obat, air minum, dan dokumen penting.',
    ],
    'Pantau MAGMA Indonesia dan informasi BPBD. Abu bisa mencapai luar KRB.',
  );

  static _Guidance? fromResponse(Map response, List<_Road> roads) {
    final data = response['data'];
    if (response['source'] != 'ai' ||
        data is! Map ||
        !data.containsKey('selected_route_id'))
      return null;
    final id = data['selected_route_id'], reason = data['alasan_rute'];
    if (roads.isEmpty
        ? id != null || reason != null
        : !roads.any((r) => r.target.id == id) ||
              reason is! String ||
              reason.length > 180)
      return null;
    final steps = List<String>.from(data['langkah_utama']);
    final String summary = data['status_ringkas'],
        note = data['peringatan_dini'];
    if (steps.length < 3 ||
        steps.length > 4 ||
        summary.length > 140 ||
        [
          summary,
          note,
          ...steps,
        ].any((s) => s.trim().isEmpty || s.length > 240))
      return null;
    return _Guidance(
      summary,
      steps,
      note,
      id: id,
      reason: reason,
      model: response['model'] as String?,
    );
  }
}

/// One session per map. Only explicit actions call analyze; cached advice never owns geometry.
class RanahEvacuationAdvisorService extends ChangeNotifier {
  static final _cache = <String, ({DateTime until, _Guidance advice})>{};
  final mapKey = GlobalKey();
  bool get isBusy => _busy;
  bool get hasResult => _shown;

  static Future<({String name, String? zone, bool covered})> inspectPoint(
    LatLng point,
  ) async {
    final a = _Assessment(point, false, await _polygons);
    return (
      name: a.volcano.name,
      zone: a.zone == null ? null : _zones[a.zone!],
      covered: a.covered,
    );
  }

  late RanahMapLocationSource _source;
  String? _failure;
  _Assessment? _assessment;
  List<_Road> _roads = [];
  _Road? _selected;
  String? _userChoice;
  ({LatLng origin, bool simulated, DateTime until, List<_Road> roads})?
  _recentRoads;
  _Guidance? _ai;
  bool _busy = false, _shown = false;
  int _generation = 0, _focus = 0;
  http.Client? _client;

  void clear() {
    _generation++;
    _client?.close();
    _client = null;
    _assessment = null;
    _selected = null;
    _userChoice = null;
    _roads = [];
    _ai = null;
    _failure = null;
    _busy = _shown = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    _client?.close();
    super.dispose();
  }

  void _select(_Road road, {bool reveal = false, bool byUser = false}) {
    if (byUser) _userChoice = road.target.id;
    _selected = road;
    _focus++;
    notifyListeners();
    final context = mapKey.currentContext;
    if (reveal && context != null)
      Scrollable.ensureVisible(context, alignment: .15);
  }

  Future<void> analyze({
    required LatLng origin,
    required RanahMapLocationSource source,
    required Future<RanahVolcanoStatus?> Function(String key) readStatus,
  }) async {
    if (_busy) return;
    clear();
    _source = source;
    final simulated = source == RanahMapLocationSource.simulation;
    final token = _generation;
    final client = _client = http.Client();
    _busy = true;
    notifyListeners();
    try {
      final polygons = await _polygons;
      if (token != _generation) return;
      final a = _assessment = _Assessment(origin, simulated, polygons);
      _shown = true;
      notifyListeners();
      Future<void> status() async {
        if (a.level != null) return;
        try {
          final info = await readStatus(
            a.key,
          ).timeout(const Duration(seconds: 6));
          a.level = eruptionActivityLevel(info?.status);
          a.radiusKm = parsePvmbgRadius(info?.recommendation);
          if (token == _generation) notifyListeners();
        } catch (_) {
          /* Unknown level never defaults to Normal. */
        }
      }

      Future<void> roads() async {
        if (!a.needsRoad) return;
        // A nearby grid cell can share advice but never a road origin.
        final recent = _recentRoads;
        if (recent != null &&
            recent.origin == origin &&
            recent.simulated == simulated &&
            recent.until.isAfter(DateTime.now())) {
          _roads = recent.roads;
          _select(_roads.first);
          return;
        }
        await for (final candidates in _candidates(client, a, polygons)) {
          if (token != _generation) return;
          _roads = candidates;
          _select(
            candidates.firstWhere(
              (r) => r.target.id == _userChoice,
              orElse: () => candidates.first,
            ),
          );
          if (candidates.any((r) => !r.offline)) {
            _recentRoads = (
              origin: origin,
              simulated: simulated,
              until: DateTime.now().add(const Duration(minutes: 20)),
              roads: candidates,
            );
          }
        }
      }

      await status();
      if (token != _generation) return;
      if (a.level == null) {
        _failure = 'missing_hazard_data';
        return;
      }
      await roads();
      if (token != _generation) return;
      final payload = {
        'latitude': double.parse(origin.latitude.toStringAsFixed(2)),
        'longitude': double.parse(origin.longitude.toStringAsFixed(2)),
        'volcano_name': a.volcano.name,
        'alert_level': a.level,
        'alert_label': _levels[a.level!],
        'in_krb': a.inside,
        if (a.zone != null) 'krb_zone': _zones[a.zone!],
        if (a.fallbackKm != null) 'radius_rekomendasi_km': a.fallbackKm,
        'is_simulation': simulated,
        'weather_summary': RanahOpenMeteoService.cachedSummary(
          origin.latitude,
          origin.longitude,
        ),
        'candidate_routes': [for (final road in _roads) road.summary],
      };
      final key = jsonEncode(payload);
      final now = DateTime.now();
      _cache.removeWhere((_, v) => !v.until.isAfter(now));
      var advice = _cache[key]?.advice;
      if (advice == null) {
        const base = String.fromEnvironment('RANAH_API_BASE_URL');
        _failure = 'invalid_base';
        final uri = Uri.parse(base.trim());
        if (!['https', 'http'].contains(uri.scheme) ||
            uri.host.isEmpty ||
            uri.userInfo.isNotEmpty ||
            uri.hasQuery ||
            uri.hasFragment)
          return;
        final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
        final api = path.endsWith('/api') ? path : '$path/api';
        _failure = 'server_unreachable';
        final response = await client
            .post(
              uri.replace(path: '$api/evakuasi/rekomendasi-ai'),
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              body: jsonEncode({
                ...payload,
                'distance_to_summit_km': double.parse(a.km.toStringAsFixed(1)),
              }),
            )
            .timeout(const Duration(seconds: 30));
        if (token != _generation) return;
        if (response.statusCode != 200) {
          _failure = 'server_http_${response.statusCode}';
          return;
        }
        _failure = 'invalid_response';
        final Map envelope = jsonDecode(utf8.decode(response.bodyBytes));
        if (envelope['source'] == 'fallback') {
          final code = envelope['fallback_reason'];
          if (code is String &&
              RegExp(r'^[a-z_]{3,32}[0-9]{0,3}$').hasMatch(code))
            _failure = code;
          return;
        }
        advice = _Guidance.fromResponse(envelope, _roads);
        if (advice == null) return;
        _cache[key] = (
          until: now.add(const Duration(minutes: 20)),
          advice: advice,
        );
      }
      _failure = null;
      _ai = advice;
      if (_roads.isNotEmpty &&
          _userChoice == null &&
          _selected?.target.id != advice.id) {
        _select(_roads.firstWhere((r) => r.target.id == advice!.id));
      }
    } on TimeoutException {
      if (token == _generation) _failure = 'timeout';
    } catch (_) {
      // Preserve the last validated local result on network, asset or schema failure.
    } finally {
      client.close();
      if (token == _generation) {
        _client = null;
        _shown = true;
        _busy = false;
        notifyListeners();
      }
    }
  }
}
