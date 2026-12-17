import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/mobile_map_data.dart';
import '../data/sample_emergency_contacts.dart';
import '../services/mobile_location_provider.dart';
import '../services/mobile_map_repository.dart';
import '../services/gunung_repository.dart';

import 'package:flutter/services.dart';

import '../widgets/volcano_interactive_map.dart';

class MapPage extends StatefulWidget {
  const MapPage({
    this.initialLocation,
    this.onOpenActivity,
    this.onOpenReport,
    this.repository,
    this.locationProvider,
    this.gunungRepository,
    this.tilesEnabled = true,
    super.key,
  });

  final DeviceLocationFix? initialLocation;
  final VoidCallback? onOpenActivity;
  final ValueChanged<Map<String, dynamic>>? onOpenReport;
  final MobileMapRepository? repository;
  final MobileLocationProvider? locationProvider;
  final GunungRepository? gunungRepository;
  final bool tilesEnabled;

  @override
  State<MapPage> createState() => _MapPageState();
}

class RanahResolvedMapLocation {
  RanahResolvedMapLocation(this.position, this.source, {double? accuracyMeters})
    : accuracyMeters = source == RanahMapLocationSource.gps
          ? accuracyMeters
          : null;
  final LatLng position;
  final RanahMapLocationSource source;
  final double? accuracyMeters;
  MapAddress? address;
  bool isResolvingAddress = true;
  bool get simulated => source == RanahMapLocationSource.simulation;
  String? get province =>
      address?.province ??
      (simulated ? RanahSimulationController.province : null);
  String get coordinates =>
      '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
  String get displayAddress {
    final name = {
      address?.village ?? address?.locality,
      address?.regency,
    }.whereType<String>().where((x) => x.isNotEmpty).join(', ');
    return name.isNotEmpty ? name : address?.displayName ?? coordinates;
  }

  String get detailAddress =>
      address?.displayName ?? address?.shortLabel ?? coordinates;
  SiagaLocation get siaga =>
      SiagaLocation(position.latitude, position.longitude, accuracyMeters);
}

// Shared route layer fits the entire canvas; reserve the visible sheet inset on Android.
class _SheetCamera extends MapControllerImpl {
  double inset = 0;
  VoidCallback? onRouteFocus;
  @override
  bool fitCamera(CameraFit fit) {
    if (fit is! FitCoordinates) return super.fitCamera(fit);
    // Initial simulation bounds contain corners; only road fits should peek.
    if (fit.coordinates.length > 1 && fit.padding == const EdgeInsets.all(36)) {
      onRouteFocus?.call();
    }
    return super.fitCamera(
      CameraFit.coordinates(
        coordinates: fit.coordinates,
        padding: EdgeInsets.fromLTRB(28, 34, 28, inset + 56),
      ),
    );
  }
}

// Hide the sheet result when the shared panel clears its own route.
class _SheetAdvisor extends RanahEvacuationAdvisorService {
  _SheetAdvisor(this.onHide);
  final VoidCallback onHide;
  @override
  void clear() {
    super.clear();
    onHide();
  }
}

class _MapPageState extends State<MapPage> {
  late final _advisor = _SheetAdvisor(() {
    _mapController.onRouteFocus = null;
    if (_requested) setState(() => _requested = false);
  });

  final _sheet = DraggableScrollableController();
  final _mapController = _SheetCamera();
  RanahResolvedMapLocation? _location;
  bool _details = false,
      _picking = false,
      _locating = false,
      _requested = false;
  int _gpsRequest = 0;
  double _height = 0, _idle = .28;
  EruptionAssessment? _assessment;
  List<Map<String, dynamic>> _records = [];
  Map<String, String?> _volcanoStatuses = {};
  bool _loaded = false;
  List<VolcanoSimulationPolygon> _zones = [];
  late final _polygons = rootBundle
      .loadString(
        'packages/ranah_accessibility/assets/geojson/ranah_krb_big_terverifikasi.geojson',
      )
      .then(parseOfficialKrbGeoJson)
      .catchError((_) => <VolcanoSimulationPolygon>[]);
  late final MobileMapRepository _repository;
  late final MobileLocationProvider _locationProvider;
  late final GunungRepository _gunungRepository;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? LaravelMobileMapRepository();
    _locationProvider =
        widget.locationProvider ?? const GeolocatorLocationProvider();
    _gunungRepository = widget.gunungRepository ?? GunungRepository();

    _loadOverviewStatuses();
    if (widget.initialLocation != null) _useSharedLocation();
  }

  @override
  void didUpdateWidget(covariant MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialLocation?.point != oldWidget.initialLocation?.point &&
        widget.initialLocation != null) {
      _useSharedLocation();
    }
  }

  void _useSharedLocation() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final fix = widget.initialLocation;
      if (fix != null &&
          RanahSimulationScope.maybeOf(context)?.isActive != true) {
        resolveMapLocation(
          fix.point,
          RanahMapLocationSource.gps,
          accuracyMeters: fix.accuracyMeters,
        );
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = RanahSimulationScope.maybeOf(context);
    if (session == null || !session.isActive) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !session.isActive) return;
      if (_location?.position != session.simulatedUserPosition ||
          _location?.simulated != true) {
        resolveMapLocation(
          session.simulatedUserPosition,
          RanahMapLocationSource.simulation,
        );
      }
      if (session.takeEvacuationRequest()) _analyzeEvacuation();
    });
  }

  void _analyzeEvacuation() {
    final l = _location;
    if (l == null) return;
    _advisor.analyze(
      origin: l.position,
      source: l.source,
      readStatus: (key) async {
        if (_volcanoStatuses[key] == null) await _loadOverviewStatuses();
        String? recommendation;
        try {
          final name = volcanoReference(key)?.name;
          if (name != null) {
            recommendation = (await _loadSiagaGuide(name)).recommendation;
          }
        } catch (_) {
          /* Radius falls back to the PVMBG level baseline. */
        }
        return (status: _volcanoStatuses[key], recommendation: recommendation);
      },
    );
    setState(() {
      _requested = true;
      _details = true;
      _picking = false;
    });
    _mapController.onRouteFocus = () {
      if (_details) _snap(.44);
    };
    _snap(.44);
  }

  Future<void> _loadOverviewStatuses() async {
    try {
      List<Map<String, dynamic>> records;
      try {
        records = (await _gunungRepository.syncGunung()).items;
      } catch (_) {
        records = (await _gunungRepository.readGunungCache()).items;
      }
      if (!mounted) return;

      _records = records;
      setState(
        () => _volcanoStatuses = {
          for (final record in records)
            normalizeVolcanoName(record['nama']?.toString() ?? ''):
                record['status_aktivitas']?.toString(),
        },
      );
    } catch (_) {
      /* No local records. */
    } finally {
      if (mounted) setState(() => _loaded = true);
    }
  }

  bool _openingOverviewReport = false;

  Future<void> _openOverviewReport(VolcanoReference reference) async {
    if (_openingOverviewReport || widget.onOpenReport == null) return;
    _openingOverviewReport = true;
    try {
      List<Map<String, dynamic>> records;
      try {
        records = (await _gunungRepository.syncGunung()).items;
      } catch (_) {
        records = (await _gunungRepository.readGunungCache()).items;
      }
      if (!mounted) return;
      final key = normalizeVolcanoName(reference.name);
      final matches = records
          .where(
            (record) =>
                normalizeVolcanoName(record['nama']?.toString() ?? '') == key &&
                int.tryParse(record['id']?.toString() ?? '') != null,
          )
          .toList();
      if (matches.length != 1) {
        throw StateError('Laporan ${reference.name} belum dapat ditemukan.');
      }
      widget.onOpenReport!(matches.single);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Laporan ${reference.name} belum tersedia. Periksa koneksi lalu coba lagi.',
            ),
          ),
        );
      }
    } finally {
      _openingOverviewReport = false;
    }
  }

  Future<SiagaGuide> _loadSiagaGuide(String name) async {
    List<Map<String, dynamic>> records;
    try {
      records = (await _gunungRepository.syncGunung()).items;
    } catch (_) {
      records = (await _gunungRepository.readGunungCache()).items;
    }
    final matches = records
        .where(
          (r) =>
              normalizeVolcanoName(r['nama']?.toString() ?? '') ==
              normalizeVolcanoName(name),
        )
        .toList();
    if (matches.length != 1) throw StateError('Laporan tidak ditemukan.');
    final id = int.tryParse(matches.single['id']?.toString() ?? '');
    if (id == null) throw StateError('ID tidak valid.');
    Map<String, dynamic> data;
    bool fromCache;
    DateTime? fetchedAt;
    try {
      final detail = await _gunungRepository.syncDetail(id);
      data = detail.data;
      fromCache = detail.isFromCache;
      fetchedAt = detail.lastCheckedAt;
    } catch (_) {
      final detail = await _gunungRepository.readDetailCache(id);
      if (detail == null) rethrow;
      data = detail.data;
      fromCache = true;
      fetchedAt = detail.lastCheckedAt;
    }
    final gunung = data['gunung'];
    if (gunung is! Map ||
        int.tryParse(gunung['id']?.toString() ?? '') != id ||
        normalizeVolcanoName(gunung['nama']?.toString() ?? '') !=
            normalizeVolcanoName(name)) {
      throw const FormatException('Identitas laporan tidak cocok.');
    }
    final reports = data['laporan'];
    final officialReports = reports is List
        ? reports.whereType<Map>().where(
            (report) =>
                (report['gunung_id'] == null ||
                    int.tryParse(report['gunung_id'].toString()) == id) &&
                report['sumber']?.toString().trim().toLowerCase() ==
                    'magma indonesia',
          )
        : <Map>[];
    final report = officialReports.isEmpty
        ? <String, dynamic>{}
        : officialReports.first;
    return SiagaGuide(
      id: id,
      name: volcanoReference(name)!.name,
      status:
          mounted &&
              RanahSimulationScope.maybeOf(context)?.isActive == true &&
              RanahSimulationScope.maybeOf(context)!.matches(name)
          ? RanahSimulationController.status
          : gunung['status_aktivitas']?.toString() ?? 'Belum tersedia',
      recommendation: report['rekomendasi']?.toString(),
      period: [
        report['periode_mulai'],
        report['periode_selesai'],
        report['periode_waktu'],
      ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
      retrievedAt:
          DateTime.tryParse(
            (report['waktu_pengambilan'] ?? gunung['waktu_pengambilan'])
                    ?.toString() ??
                '',
          ) ??
          fetchedAt,
      source:
          (report['sumber'] ?? gunung['sumber_data'])?.toString() ??
          'Sumber belum tersedia',
      fromCache: fromCache,
    );
  }

  void _openSiagaPreview() {
    final location = _location!.siaga;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SiagaLocationPage(
          autoLocate: false,
          initialAssessment: _assessment,
          initialLocation: location,
          readLocation: () async => location,
          loadGuide: _loadSiagaGuide,
          onOpenReport: (guide) {
            Navigator.of(context).pop();
            widget.onOpenReport?.call({'id': guide.id, 'nama': guide.name});
          },
          contacts: [
            for (final contact in sampleEmergencyContacts.take(3))
              QuickEmergencyContact(
                name: contact.organization,
                numbers: contact.dialNumbers,
                verified: contact.numberVerified,
                icon: contact.icon,
                source:
                    '${contact.sourceTitle} (${contact.sourceOrganization}), ${contact.sourceAccessedAt}.\n${contact.sourceUrl}',
              ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _sheet.dispose();
    _mapController.dispose();
    _advisor.dispose();
    if (widget.repository == null) _repository.close();
    super.dispose();
  }

  bool _sameProvince(String? first, String second) {
    String normalize(String value) => value
        .toLowerCase()
        .replaceFirst(RegExp(r'^(provinsi|province)\s+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return first != null && normalize(first) == normalize(second);
  }

  void _snap(double fraction) {
    _mapController.inset = _height * fraction;
    if (!_sheet.isAttached) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _sheet.jumpTo(fraction);
    } else {
      _sheet.animateTo(
        fraction,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _center() {
    final loc = _location;
    if (loc != null) {
      _mapController.move(
        loc.position,
        11,
        offset: Offset(0, -_mapController.inset / 2),
      );
    } else {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds(const LatLng(-11, 94), const LatLng(6, 141)),
          padding: EdgeInsets.fromLTRB(12, 12, 12, _mapController.inset + 24),
        ),
      );
    }
  }

  Future<void> _gps() async {
    final request = ++_gpsRequest;
    _advisor.clear();
    setState(() {
      _locating = true;
      _requested = false;
      _picking = false;
    });
    try {
      final fix = await _locationProvider.currentFix();
      if (!mounted || _gpsRequest != request) return;
      if (!fix.isValid) throw const FormatException();
      resolveMapLocation(
        fix.point,
        RanahMapLocationSource.gps,
        accuracyMeters: fix.accuracyMeters,
      );
    } catch (_) {
      if (mounted && _gpsRequest == request) {
        setState(() => _locating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Lokasi belum tersedia. Periksa izin GPS atau pilih titik manual.',
            ),
          ),
        );
      }
    }
  }

  void resolveMapLocation(
    LatLng point,
    RanahMapLocationSource source, {
    double? accuracyMeters,
  }) {
    final l = RanahResolvedMapLocation(
      point,
      source,
      accuracyMeters: accuracyMeters,
    );
    _gpsRequest++;
    _mapController.onRouteFocus = null;
    _advisor.clear();
    if (l.simulated && point == RanahSimulationController.start) {
      l.address = const MapAddress(
        village: 'Batu Palano',
        regency: 'Agam',
        province: RanahSimulationController.province,
        displayName: RanahSimulationController.address,
      );
      l.isResolvingAddress = false;
    }
    setState(() {
      _location = l;
      _assessment = null;
      _zones = [];
      _details = true;
      _locating = _picking = _requested = false;
    });
    _snap(.44);
    _center();
    final coordinates = DeviceCoordinates(
      latitude: point.latitude,
      longitude: point.longitude,
    );
    if (l.isResolvingAddress) _address(l, coordinates);
    _assess(l, coordinates);
  }

  Future<void> _address(
    RanahResolvedMapLocation l,
    DeviceCoordinates coordinates,
  ) async {
    MapAddress? address;
    try {
      address = await _repository
          .lookupAddress(coordinates)
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      /* Coordinates remain visible. */
    }
    if (!mounted || l != _location) return;
    if (l.source == RanahMapLocationSource.gps) {
      updateContactRegion(address?.regency, address?.province);
    }
    setState(() {
      l.address = address;
      l.isResolvingAddress = false;
    });
  }

  Future<void> _assess(
    RanahResolvedMapLocation l,
    DeviceCoordinates coordinates,
  ) async {
    final remote = _repository
        .analyze(coordinates)
        .timeout(const Duration(seconds: 12))
        .then<MapHazardResult?>((v) => v, onError: (_) => null);
    final polygons = await _polygons;
    if (!mounted || l != _location) return;
    final hits =
        polygons.where((z) => _contains(z.polygon, l.position)).toList()
          ..sort((a, b) => b.zone.length.compareTo(a.zone.length));
    final name = hits.firstOrNull?.volcano ?? l.siaga.nearest.name;
    final zones = polygons
        .where(
          (z) => normalizeVolcanoName(z.volcano) == normalizeVolcanoName(name),
        )
        .toList();
    var features = [
      for (final z in hits)
        EruptionKrbFeature(
          volcanoName: z.volcano,
          zone: 'KRB ${z.zone}',
          mapYear: z.sourceYear,
        ),
    ];
    var status = hits.isNotEmpty
        ? 'hasil_tersedia'
        : zones.isEmpty
        ? 'unknown'
        : 'no_data';
    final reports = <SiagaGuide>[];
    EruptionAssessment result() => assessEruptionLocation(
      spatialStatus: status,
      features: features,
      reports: reports,
      accuracyMeters: l.accuracyMeters,
      simulatedPoint: l.source != RanahMapLocationSource.gps,
    );
    setState(() {
      _zones = zones;
      _assessment = result();
    });
    final spatial = await remote;
    if (!mounted || l != _location) return;
    if (spatial != null &&
        spatial.volcanoFeatures.isNotEmpty &&
        spatial.volcanoStatus == 'hasil_tersedia') {
      features = spatial.volcanoFeatures.toList()
        ..sort((a, b) => b.zone.length.compareTo(a.zone.length));
      status = spatial.volcanoStatus;
      setState(() => _assessment = result());
    }
    for (final name in features.map((f) => f.volcanoName).toSet()) {
      try {
        reports.add(await _loadSiagaGuide(name));
      } catch (_) {
        /* Keep spatial evidence without a report. */
      }
      if (!mounted || l != _location) return;
    }
    setState(() => _assessment = result());
  }

  void _pick(bool enabled) {
    setState(() {
      _gpsRequest++;
      _locating = false;
      _picking = enabled;
      _details = !enabled && _location != null;
    });
    _snap(_details ? 0.44 : _idle);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.ranah;
    final sim = RanahSimulationScope.maybeOf(context);
    final active = sim?.isActive == true;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final l = _location;
    final statuses = {
      ..._volcanoStatuses,
      if (active) 'marapi': RanahSimulationController.status,
    };
    return LayoutBuilder(
      builder: (context, box) {
        _height = box.maxHeight;
        _idle = ((158 + 48 * (scale - 1)) / box.maxHeight).clamp(.12, .57);
        if (!_sheet.isAttached) _mapController.inset = _idle * _height;
        return Stack(
          fit: StackFit.expand,
          children: [
            FlutterMap(
              key: _advisor.mapKey,
              mapController: _mapController,
              options: MapOptions(
                initialCameraFit: CameraFit.bounds(
                  bounds: LatLngBounds(
                    const LatLng(-11, 94),
                    const LatLng(6, 141),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    12,
                    12,
                    12,
                    _idle * _height + 34,
                  ),
                ),
                minZoom: 2,
                maxZoom: 18,
                onTap: (_, point) {
                  if (active) {
                    sim!.select(point);
                    if (_picking) _pick(false);
                  } else if (_picking) {
                    resolveMapLocation(point, RanahMapLocationSource.manual);
                  }
                },
              ),
              children: [
                if (widget.tilesEnabled)
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.ranah_mobile',
                    maxNativeZoom: 19,
                  ),
                if (_zones.isNotEmpty && !active && !_requested)
                  PolygonLayer(polygons: [for (final z in _zones) z.polygon]),
                MarkerLayer(
                  markers: [
                    for (final v in volcanoReferences.values)
                      Marker(
                        point: LatLng(v.latitude, v.longitude),
                        width: 44,
                        height: 44,
                        child: IgnorePointer(
                          ignoring: _picking,
                          child: Tooltip(
                            key: ValueKey(
                              'overview-volcano-${normalizeVolcanoName(v.name)}',
                            ),
                            triggerMode: TooltipTriggerMode.manual,
                            message:
                                'Gunung ${v.name} · ${statuses[normalizeVolcanoName(v.name)] ?? 'Status belum tersedia'}',
                            child: IconButton(
                              tooltip: null,
                              onPressed: () => _openOverviewReport(v),
                              icon: Icon(
                                Icons.terrain,
                                color: eruptionActivityColor(
                                  statuses[normalizeVolcanoName(v.name)],
                                ),
                                shadows: const [
                                  Shadow(color: Colors.white, blurRadius: 3),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (!active && l != null)
                      Marker(
                        point: l.position,
                        child: Icon(
                          Icons.my_location,
                          color: t.accent,
                          size: 30,
                          shadows: const [
                            Shadow(color: Colors.black54, blurRadius: 3),
                          ],
                        ),
                      ),
                  ],
                ),
                if (active || _requested)
                  EvacuationRoadLayer(
                    advisor: _advisor,
                    simulatedPosition: active
                        ? sim!.simulatedUserPosition
                        : null,
                  ),
              ],
            ),
            if (_picking)
              Positioned(
                top: active ? 64 : 10,
                left: 12,
                right: 12,
                child: Material(
                  color: t.surfaceRaised,
                  borderRadius: BorderRadius.circular(24),
                  child: Row(
                    children: [
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Text('Ketuk titik mana saja di peta'),
                      ),
                      TextButton(
                        onPressed: () => _pick(false),
                        child: const Text('Batal'),
                      ),
                    ],
                  ),
                ),
              ),
            ListenableBuilder(
              listenable: _sheet,
              builder: (context, _) {
                final bottom = _sheet.isAttached
                    ? _sheet.pixels
                    : _idle * _height;
                final space = _height - bottom;
                return Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: bottom + 10,
                      child: Center(
                        child: Tooltip(
                          message:
                              'I Normal · II Waspada · III Siaga · IV Awas',
                          triggerMode: TooltipTriggerMode.tap,
                          child: Material(
                            color: t.surfaceRaised.withValues(alpha: .95),
                            borderRadius: BorderRadius.circular(24),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final level in [
                                    'I',
                                    'II',
                                    'III',
                                    'IV',
                                  ]) ...[
                                    Icon(
                                      Icons.terrain,
                                      size: 16,
                                      color: eruptionActivityColor(
                                        'Level $level',
                                      ),
                                    ),
                                    Text(
                                      ' $level  ',
                                      style: TextStyle(
                                        color: t.textPrimary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (space > 125)
                      Positioned(
                        right: 10,
                        bottom: bottom + 52,
                        child: Material(
                          color: t.surfaceRaised,
                          borderRadius: BorderRadius.circular(22),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (space > 260)
                                for (final d in [1, -1])
                                  IconButton(
                                    tooltip: d > 0 ? 'Perbesar' : 'Perkecil',
                                    onPressed: () {
                                      final c = _mapController.camera;
                                      _mapController.move(c.center, c.zoom + d);
                                    },
                                    icon: Icon(
                                      d > 0 ? Icons.add : Icons.remove,
                                    ),
                                  ),
                              IconButton(
                                tooltip: 'Pusatkan peta',
                                onPressed: () {
                                  _mapController.inset = bottom;
                                  _center();
                                },
                                icon: const Icon(Icons.center_focus_strong),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            DraggableScrollableSheet(
              controller: _sheet,
              initialChildSize: _details ? 0.44 : _idle,
              minChildSize: _details ? 0.28 : _idle,
              maxChildSize: .82,
              snap: true,
              snapSizes: [if (_details) .44],
              shouldCloseOnMinExtent: false,
              builder: (context, scroll) => DecoratedBox(
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: t.textPrimary.withValues(alpha: .24),
                    ),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 16,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  child: RanahGlassEdge(
                    radius: 24,
                    lit: true,
                    child: CustomScrollView(
                      controller: scroll,
                      slivers: [
                        PinnedHeaderSliver(
                          child: ColoredBox(
                            color: t.surface,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Center(
                                  child: Container(
                                    width: 36,
                                    height: 4,
                                    margin: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: t.textMuted,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ),
                                if (_details && l != null) _header(l),
                              ],
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 32),
                          sliver: SliverList.list(
                            children: [
                              if (!_details) _actions(sim, scale),
                              if (_details && l != null) ...[
                                _status(scale),
                                AnimatedSize(
                                  duration:
                                      MediaQuery.disableAnimationsOf(context)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 220),
                                  alignment: Alignment.topCenter,
                                  child: _requested
                                      ? Padding(
                                          padding: const EdgeInsets.only(
                                            top: 12,
                                          ),
                                          child: EvacuationPanel(
                                            advisor: _advisor,
                                            onAnalyze: _analyzeEvacuation,
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                                ..._nearby(l, statuses),
                                const SizedBox(height: 12),
                                Text(
                                  '${l.detailAddress} · ${l.coordinates}',
                                  style: TextStyle(color: t.textSecondary),
                                ),
                              ],
                              TextButton(
                                onPressed: () => launchUrl(
                                  Uri.parse(
                                    'https://www.openstreetmap.org/copyright',
                                  ),
                                ),
                                child: const Text(
                                  '© OpenStreetMap contributors',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 4,
              top: _picking ? null : 4,
              bottom: _picking ? _idle * _height + 50 : null,
              child: Material(
                color: t.surface.withValues(alpha: .9),
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  onTap: () => launchUrl(
                    Uri.parse('https://www.openstreetmap.org/copyright'),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Text(
                      '© OpenStreetMap',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _actions(RanahSimulationController? sim, double scale) {
    final t = context.ranah;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final active = sim?.isActive == true;
    Widget pill(
      String label,
      IconData icon,
      VoidCallback? tap, {
      Color? highlight,
    }) => RanahGlassBentoCard(
      radius: 24,
      padding: EdgeInsets.zero,
      background: highlight ?? t.surfaceRaised,
      onTap: tap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: t.textPrimary),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: t.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final actions = [
      pill(
        'Pilih Manual',
        Icons.touch_app_outlined,
        () => _pick(!_picking),
        highlight: _picking ? t.accentSoft : null,
      ),
      pill('Laporan', Icons.terrain_outlined, widget.onOpenActivity),
      pill(
        'Simulasi',
        Icons.school_outlined,
        sim?.toggle,
        highlight: active ? t.eruptionBg : null,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 50),
            backgroundColor: dark ? t.accent : const Color(0xff10283d),
            foregroundColor: dark ? const Color(0xff071b26) : Colors.white,
          ),
          onPressed: _locating
              ? null
              : () {
                  if (active) {
                    _pick(false);
                    _center();
                  } else {
                    _gps();
                  }
                },
          child: Row(
            children: [
              const Icon(Icons.my_location, size: 20),
              Expanded(
                child: Text(
                  _locating
                      ? 'Mencari lokasi…'
                      : active
                      ? 'Lokasi simulasi'
                      : 'Temukan Lokasi Saya',
                  textAlign: TextAlign.center,
                ),
              ),
              const Icon(Icons.arrow_forward, size: 18),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (scale >= 1.30)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 8,
              children: [
                for (final a in actions) SizedBox(width: 152, child: a),
              ],
            ),
          )
        else
          Row(
            spacing: 8,
            children: [for (final a in actions) Expanded(child: a)],
          ),
        if (_location != null && !_picking)
          TextButton(
            onPressed: () => _pick(false),
            child: const Text('Detail lokasi'),
          ),
      ],
    );
  }

  Widget _header(RanahResolvedMapLocation l) {
    final t = context.ranah;
    final gps = l.source == RanahMapLocationSource.gps;
    final label = l.simulated
        ? 'SIMULASI'
        : gps
        ? 'GPS'
        : 'LOKASI MANUAL';
    final meta = gps
        ? l.accuracyMeters == null
              ? 'Lokasi perangkat'
              : 'Akurasi ±${l.accuracyMeters!.round()} m'
        : l.simulated
        ? 'Titik simulasi Marapi'
        : 'Titik pilihan manual';
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 4, 12),
      child: Row(
        children: [
          Icon(Icons.place_outlined, color: t.accent),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.isResolvingAddress ? 'Mencari alamat…' : l.displayAddress,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: l.simulated ? t.eruptionBg : t.accentSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: l.simulated ? t.eruptionText : t.accent,
                    ),
                  ),
                ),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: gps ? 'Perbarui lokasi' : 'Ganti titik',
            onPressed: gps ? _gps : () => _pick(true),
            icon: Icon(gps ? Icons.refresh : Icons.edit_location_alt_outlined),
          ),
          IconButton(
            tooltip: 'Tutup',
            onPressed: () {
              setState(() => _details = false);
              _snap(_idle);
            },
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _status(double scale) {
    final t = context.ranah;
    final a = _assessment;
    final inside = a?.zone != null;
    final outside = a?.kind == EruptionAssessmentKind.noIntersection;
    final buttons = [
      FilledButton.icon(
        onPressed: _analyzeEvacuation,
        icon: const Icon(Icons.route, size: 16),
        label: Text(_requested ? 'Perbarui Analisis' : 'Jalur Evakuasi'),
      ),
      OutlinedButton.icon(
        onPressed: a == null ? null : _openSiagaPreview,
        icon: const Icon(Icons.shield_outlined, size: 16),
        label: const Text('Panduan'),
      ),
    ];
    return RanahGlassBentoCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            inside
                ? 'DI DALAM ZONA KRB · ${a!.zone}'
                : outside
                ? 'DI LUAR ZONA BAHAYA KRB'
                : a == null
                ? 'MEMERIKSA KRB'
                : 'KRB BELUM TERKONFIRMASI',
            style: TextStyle(
              color: inside
                  ? t.eruptionText
                  : outside
                  ? t.accent
                  : t.textSecondary,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            a?.title ?? 'Status KRB & Siaga Erupsi',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
            ),
          ),
          if (a?.guide case final g?)
            Text(
              g.status.contains('SIMULASI')
                  ? g.status
                  : '${g.status} · Sumber: ${g.source}',
            ),
          if (a?.guide?.recommendation case final recommendation?)
            if (!a!.guide!.status.contains('SIMULASI'))
              Text(
                recommendation,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
          if (a != null)
            Text(
              inside
                  ? 'Ikuti arahan petugas. Hindari lembah dan alur sungai.'
                  : a.reason,
              style: TextStyle(color: t.textSecondary, height: 1.45),
            ),
          const SizedBox(height: 12),
          ButtonTheme(
            child: scale >= 1.25
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: buttons,
                  )
                : Row(
                    spacing: 8,
                    children: [for (final b in buttons) Expanded(child: b)],
                  ),
          ),
        ],
      ),
    );
  }

  List<Widget> _nearby(
    RanahResolvedMapLocation l,
    Map<String, String?> statuses,
  ) {
    final t = context.ranah;
    final province = l.province;
    if (province == null) {
      return [
        if (!l.isResolvingAddress)
          const Text('Provinsi belum teridentifikasi.'),
      ];
    }
    final rows =
        [
          for (final r in _records)
            if (_sameProvince(r['provinsi']?.toString(), province))
              (record: r, km: _distanceKm(r, l.position)),
        ]..sort(
          (a, b) =>
              (a.km ?? double.infinity).compareTo(b.km ?? double.infinity),
        );
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Text(
          'Gunung Terdekat · $province',
          style: TextStyle(color: t.textSecondary, fontWeight: FontWeight.w600),
        ),
      ),
      if (rows.isEmpty)
        Text(_loaded ? 'Data gunung belum tersedia.' : 'Memuat gunung…'),
      for (final row in rows)
        Builder(
          builder: (context) {
            final name = row.record['nama'].toString();
            final status = statuses[normalizeVolcanoName(name)];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: t.surfaceRaised,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => widget.onOpenReport?.call(row.record),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(
                          Icons.terrain,
                          color: eruptionActivityColor(status),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            children: [
                              Text(
                                name,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (row.km != null)
                                Text(
                                  '${row.km!.toStringAsFixed(1)} km',
                                  style: const TextStyle(
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              Text(
                                status ?? 'Status belum tersedia',
                                style: TextStyle(color: t.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.circle,
                          size: 9,
                          color: eruptionActivityColor(status),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
    ];
  }
}

bool _contains(Polygon polygon, LatLng p) {
  if (!polygon.boundingBox.contains(p)) return false;
  bool inside = false;
  for (final ring in [polygon.points, ...?polygon.holePointsList]) {
    for (int i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[i], b = ring[j];
      final cross =
          (b.longitude - a.longitude) * (p.latitude - a.latitude) -
          (b.latitude - a.latitude) * (p.longitude - a.longitude);
      if (cross.abs() < 1e-14 &&
          (p.latitude - a.latitude) * (p.latitude - b.latitude) <= 0 &&
          (p.longitude - a.longitude) * (p.longitude - b.longitude) <= 0) {
        return true;
      }
      if ((a.latitude > p.latitude) != (b.latitude > p.latitude) &&
          (cross > 0) == (b.latitude > a.latitude)) {
        inside = !inside;
      }
    }
  }
  return inside;
}

double? _distanceKm(Map<String, dynamic> record, LatLng p) {
  final ref = volcanoReference(record['nama']?.toString() ?? '');
  if (ref != null) {
    return const Distance(roundResult: false)(
          p,
          LatLng(ref.latitude, ref.longitude),
        ) /
        1000;
  }
  final lat = double.tryParse('${record['latitude']}'),
      lon = double.tryParse('${record['longitude']}');
  if (record['status_validasi_koordinat'] != 'terverifikasi' ||
      lat == null ||
      lon == null ||
      !(lat.abs() <= 90 && lon.abs() <= 180)) {
    return null;
  }
  return const Distance(roundResult: false)(p, LatLng(lat, lon)) / 1000;
}
