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
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_card_surface.dart';
import '../widgets/app_page_banner.dart';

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

class _MapPageState extends State<MapPage> {
  static const _autoRouteRadiusKm = 10.0;
  final MapController _mapController = MapController();
  late final MobileMapRepository _repository;
  late final MobileLocationProvider _locationProvider;
  late final GunungRepository _gunungRepository;
  bool _locationLoading = false;
  bool _mapGuideLoading = false;
  SiagaGuide? _mapGuide;
  EruptionAssessment? _mapAssessment;
  Map<String, String?> _volcanoStatuses = const {};
  String? _mapGuideError;
  bool _locationRequested = false;
  bool _routeConsentGiven = false;
  bool _addressLoading = false;
  // ignore: unused_field
  bool _hazardLoading = false;
  // ignore: unused_field
  bool _osmLoading = false;
  bool _gunungLoading = false;
  // ignore: unused_field
  bool _routeLoading = false;
  DeviceLocationFix? _location;
  MapAddress? _address;
  // ignore: unused_field
  MapHazardResult? _hazards;
  MapOsmDataset? _osm;
  WalkingRoute? _route;
  MapOsmFeature? _selectedDestination;
  List<Map<String, dynamic>> _nearbyVolcanoes = const [];
  bool _simulatedVolcanoesLoaded = false;
  String? _locationError;
  String? _addressError;
  // ignore: unused_field
  String? _hazardError;
  // ignore: unused_field
  String? _osmError;
  String? _gunungError;
  // ignore: unused_field
  String? _routeError;
  int _locationGeneration = 0;
  int _routeGeneration = 0;
  LatLng? _simulationPoint;
  bool _simulationMode = false;
  bool _simulationAnalyzing = false;
  EruptionAssessment? _simulationAssessment;
  SiagaGuide? _simulationGuide;
  String? _simulationError;
  int _simulationRequest = 0;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? LaravelMobileMapRepository();
    _locationProvider =
        widget.locationProvider ?? const GeolocatorLocationProvider();
    _gunungRepository = widget.gunungRepository ?? GunungRepository();
    if (widget.initialLocation != null) _useSharedLocation();
    unawaited(_loadOverviewStatuses());
  }

  @override
  void didUpdateWidget(covariant MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialLocation != null &&
        oldWidget.initialLocation?.point != widget.initialLocation?.point &&
        (!_locationRequested ||
            RanahSimulationScope.maybeOf(context)?.isActive == true)) {
      _useSharedLocation();
    }
  }

  void _useSharedLocation() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _findLocation();
    });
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
      setState(
        () => _volcanoStatuses = {
          for (final record in records)
            normalizeVolcanoName(record['nama']?.toString() ?? ''):
                record['status_aktivitas']?.toString(),
        },
      );
    } catch (_) {
      /* Markers remain unknown. */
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
    final simulation = RanahSimulationScope.maybeOf(context);
    final simulatedPoint = simulation?.isActive == true
        ? simulation!.simulatedUserPosition
        : null;
    final location = _location;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SiagaLocationPage(
          autoLocate: true,
          initialAssessment: simulatedPoint == null
              ? _mapAssessment
              : simulation!.simulatedAssessment,
          initialLocation: simulatedPoint != null
              ? SiagaLocation(
                  simulatedPoint.latitude,
                  simulatedPoint.longitude,
                  0,
                )
              : location == null
              ? null
              : SiagaLocation(
                  location.latitude,
                  location.longitude,
                  location.accuracyMeters,
                ),
          readLocation: () async {
            if (simulatedPoint != null) {
              return SiagaLocation(
                simulatedPoint.latitude,
                simulatedPoint.longitude,
                0,
              );
            }
            final fix = await _locationProvider.currentFix();
            return SiagaLocation(
              fix.latitude,
              fix.longitude,
              fix.accuracyMeters,
            );
          },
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
    if (widget.repository == null) _repository.close();
    super.dispose();
  }

  void _enableSimulationMode() {
    _simulationRequest++;
    setState(() {
      _simulationMode = true;
      _simulationPoint = null;
      _simulationAnalyzing = false;
      _simulationAssessment = null;
      _simulationGuide = null;
      _simulationError = null;
    });
  }

  void _disableSimulationMode() {
    _simulationRequest++;
    setState(() {
      _simulationMode = false;
      _simulationPoint = null;
      _simulationAnalyzing = false;
      _simulationAssessment = null;
      _simulationGuide = null;
      _simulationError = null;
    });
  }

  Future<void> _analyzeSimulationPoint(LatLng point) async {
    final request = ++_simulationRequest;
    setState(() {
      _simulationAnalyzing = true;
      _simulationAssessment = null;
      _simulationGuide = null;
      _simulationError = null;
    });
    try {
      final spatial = await _repository
          .analyze(
            DeviceCoordinates(
              latitude: point.latitude,
              longitude: point.longitude,
            ),
          )
          .timeout(const Duration(seconds: 40));
      final reports = <SiagaGuide>[];
      for (final name
          in spatial.volcanoFeatures.map((f) => f.volcanoName).toSet()) {
        try {
          reports.add(await _loadSiagaGuide(name));
        } catch (_) {
          /* Unknown status remains unknown. */
        }
      }
      final assessment = assessEruptionLocation(
        spatialStatus: spatial.volcanoStatus,
        features: spatial.volcanoFeatures,
        reports: reports,
        accuracyMeters: null,
        simulatedPoint: true,
      );
      if (!mounted || request != _simulationRequest) return;
      setState(() {
        _simulationPoint = point;
        _simulationAnalyzing = false;
        _simulationAssessment = assessment;
        _simulationGuide = assessment.guide;
      });
    } catch (_) {
      if (!mounted || request != _simulationRequest) return;
      setState(() {
        _simulationAnalyzing = false;
        _simulationError =
            'Analisis lokasi manual belum dapat dimuat. Coba lagi.';
      });
    }
  }

  Widget _buildSimulationPanel() {
    final point = _simulationPoint;
    final assessment = _simulationAssessment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          point == null
              ? 'Ketuk peta untuk memilih lokasi manual.'
              : 'Lokasi manual: ${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}',
        ),
        if (_simulationError case final error?) Text(error),
        if (assessment == null && !_simulationAnalyzing)
          ManualCoordinateButton(
            onSelected: (lat, lon) => setState(() {
              _simulationPoint = LatLng(lat, lon);
              _simulationError = null;
            }),
          ),
        if (point != null && assessment == null)
          const Text(
            'Dengan memilih Gunakan titik ini, koordinat dikirim ke layanan RANAH dan BIG untuk memeriksa peta.',
          ),
        if (point != null && assessment == null)
          FilledButton(
            onPressed: _simulationAnalyzing
                ? null
                : () => _analyzeSimulationPoint(point),
            child: Text(
              _simulationAnalyzing ? 'Menganalisis…' : 'Gunakan titik ini',
            ),
          ),
        if (assessment != null) ...[
          SiagaMapCard(
            volcanoName: _simulationGuide?.name ?? 'Lokasi manual',
            assessment: assessment,
            onOpenGuide: _openSimulationGuide,
          ),
          OutlinedButton(
            onPressed: _enableSimulationMode,
            child: const Text('Ganti titik'),
          ),
          OutlinedButton(
            onPressed: _disableSimulationMode,
            child: const Text('Hapus titik'),
          ),
        ],
      ],
    );
  }

  void _openSimulationGuide() {
    final point = _simulationPoint;
    if (point == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SiagaLocationPage(
          manualPoint: true,
          initialAssessment: _simulationAssessment,
          initialLocation: SiagaLocation(point.latitude, point.longitude, null),
          readLocation: () async {
            final fix =
                RanahSimulationScope.maybeOf(context)?.isActive == true &&
                    widget.initialLocation != null
                ? widget.initialLocation!
                : await _locationProvider.currentFix();
            return SiagaLocation(
              fix.latitude,
              fix.longitude,
              fix.accuracyMeters,
            );
          },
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
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final simulation = RanahSimulationScope.maybeOf(context);
    final simActive = simulation?.isActive == true;
    final simPoint = simActive ? simulation!.simulatedUserPosition : null;
    final simFix = simPoint == null
        ? null
        : DeviceLocationFix(
            latitude: simPoint.latitude,
            longitude: simPoint.longitude,
            accuracyMeters: 0,
            measuredAt: DateTime.utc(2026),
          );
    final mapFix = simFix ?? _location;
    if (simActive && !_simulatedVolcanoesLoaded && !_gunungLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_simulatedVolcanoesLoaded && !_gunungLoading) {
          _loadSimulatedVolcanoes();
        }
      });
    }
    return DecoratedBox(
      decoration: AppBackground.of(context),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: RanahContours(color: tokens.contourColor),
            ),
          ),
          Positioned.fill(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
              children: [
                _MapTitlePanel(),
                if (_locationRequested)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                    child: _MapBackButton(onPressed: _backToMapStart),
                  ),
                SizedBox(height: 14),
                _InteractiveMobileMap(
                  key: ValueKey(_simulationMode),
                  controller: _mapController,
                  statuses: {
                    ..._volcanoStatuses,
                    if (simActive) 'marapi': RanahSimulationController.status,
                  },
                  location: _location,
                  features: _osm?.features ?? const [],
                  route: _route,
                  selectedDestinationId: _selectedDestination?.id,
                  onSelectDestination: _selectDestination,
                  tilesEnabled: widget.tilesEnabled,
                  onVolcanoTap: _openOverviewReport,
                  simulationPoint: _simulationPoint,
                  onTap:
                      _simulationMode &&
                          !_simulationAnalyzing &&
                          _simulationAssessment == null
                      ? (_, point) {
                          setState(() {
                            _simulationPoint = point;
                            _simulationAssessment = null;
                            _simulationGuide = null;
                            _simulationError = null;
                          });
                        }
                      : null,
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: EruptionLevelLegend(),
                ),
                if (!_locationRequested && !_simulationMode) ...[
                  const SizedBox(height: 14),
                  _LocationAction(
                    onTap: _findLocation,
                    loading: _locationLoading,
                  ),
                ],
                if (!_locationLoading && _simulationAssessment == null) ...[
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: OutlinedButton.icon(
                      key: const ValueKey('simulate-point'),
                      onPressed: _simulationMode
                          ? _disableSimulationMode
                          : _enableSimulationMode,
                      icon: Icon(
                        _simulationMode
                            ? Icons.close_rounded
                            : Icons.touch_app_rounded,
                        size: 18,
                      ),
                      label: Text(
                        _simulationMode ? 'Batal' : 'Atur Lokasi Manual',
                      ),
                    ),
                  ),
                ],
                if (_simulationMode) ...[const SizedBox(height: 8)],
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final simulation = RanahSimulationScope.maybeOf(context);
                      if (simulation?.isActive != true && _simulationMode) {
                        _disableSimulationMode();
                      }
                      simulation?.toggle();
                    },
                    icon: const Icon(Icons.school_outlined),
                    label: const Text('Mode Simulasi'),
                  ),
                ),
                if (_simulationMode) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: _buildSimulationPanel(),
                  ),
                ],
                if ((_locationRequested || simActive) && !_simulationMode) ...[
                  if (mapFix != null) ...[
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: SiagaMapCard(
                        volcanoName: simActive
                            ? 'Marapi'
                            : SiagaLocation(
                                mapFix.latitude,
                                mapFix.longitude,
                                mapFix.accuracyMeters,
                              ).nearest.name,
                        guide: simActive ? null : _mapGuide,
                        assessment: simActive
                            ? simulation!.simulatedAssessment
                            : _mapAssessment,
                        loading: simActive ? false : _mapGuideLoading,
                        error: simActive ? null : _mapGuideError,
                        onOpenGuide: simActive || _mapAssessment != null
                            ? _openSiagaPreview
                            : null,
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 10),
                _ActivityReportHeading(onTap: widget.onOpenActivity),
                if ((_locationRequested || simActive) && !_simulationMode) ...[
                  const SizedBox(height: 12),
                  _LocationSummary(
                    location: mapFix,
                    address: _address,
                    locationLoading: _locationLoading,
                    loading: _addressLoading,
                    error: simActive ? null : _addressError,
                    onRetry: _locationError == null
                        ? _retryAddress
                        : _findLocation,
                    locationError: simActive ? null : _locationError,
                  ),
                  const SizedBox(height: 12),
                  _NearbyVolcanoPanel(
                    items: simActive
                        ? [
                            for (final item in _nearbyVolcanoes)
                              simulation!.project(item),
                          ]
                        : _nearbyVolcanoes,
                    province: simActive
                        ? RanahSimulationController.province
                        : _address?.province,
                    location: mapFix,
                    loading: _gunungLoading,
                    error: simActive ? null : _gunungError,
                    onRetry: _retryVolcanoes,
                    onOpenReport: widget.onOpenReport,
                    onOpenActivity: widget.onOpenActivity,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _findLocation() async {
    if (_simulationMode) _disableSimulationMode();
    if (_locationLoading) return;
    _routeConsentGiven = true;

    setState(() {
      _locationRequested = true;
      _locationLoading = true;
      _locationError = null;
      _locationGeneration++;
      _routeGeneration++;
      _route = null;
      // ignore: unused_field
      _routeError = null;
      _routeLoading = false;
      _location = null;
      _mapAssessment = null;
      _mapGuide = null;
      _address = null;
      // ignore: unused_field
      _hazards = null;
      _osm = null;
      _nearbyVolcanoes = const [];
      _simulatedVolcanoesLoaded = false;
    });
    final generation = _locationGeneration;
    try {
      final fix =
          widget.initialLocation ?? await _locationProvider.currentFix();
      if (!mounted) return;
      if (generation != _locationGeneration) return;
      setState(() {
        if (RanahSimulationScope.maybeOf(context)?.isActive != true) {
          updateContactRegion(null, null);
        }
        _location = fix;
        _address = null;
        _hazards = null;
        _osm = null;
        _route = null;
        _selectedDestination = null;
        _nearbyVolcanoes = const [];
        _locationLoading = false;
        _addressLoading = true;
        _hazardLoading = true;
        _osmLoading = true;
        _gunungLoading = true;
        _routeLoading = false;
        _addressError = null;
        // ignore: unused_field
        _hazardError = null;
        // ignore: unused_field
        _osmError = null;
        _gunungError = null;
        _routeError = null;
      });
      _mapController.move(LatLng(fix.latitude, fix.longitude), 10);
      final coordinates = DeviceCoordinates(
        latitude: fix.latitude,
        longitude: fix.longitude,
      );
      final addressFuture = _loadAddress(coordinates, generation);
      final volcanoFuture = _loadVolcanoes(generation, addressFuture);
      setState(() {
        _mapGuide = null;
        _mapAssessment = null;
        _mapGuideError = null;
        _mapGuideLoading = true;
      });
      try {
        final spatial = await _repository
            .analyze(coordinates)
            .timeout(const Duration(seconds: 40));
        final reports = <SiagaGuide>[];
        for (final name
            in spatial.volcanoFeatures.map((f) => f.volcanoName).toSet()) {
          try {
            reports.add(await _loadSiagaGuide(name));
          } catch (_) {
            /* Unknown status remains unknown. */
          }
        }
        final assessment = assessEruptionLocation(
          spatialStatus: spatial.volcanoStatus,
          features: spatial.volcanoFeatures,
          reports: reports,
          accuracyMeters: fix.accuracyMeters,
        );
        if (mounted && generation == _locationGeneration) {
          setState(() {
            _mapAssessment = assessment;
            _mapGuide = assessment.guide;
            _hazards = spatial;
            _hazardLoading = false;
          });
        }
      } catch (_) {
        if (mounted && generation == _locationGeneration) {
          setState(() {
            _mapAssessment = const EruptionAssessment(
              kind: EruptionAssessmentKind.unknown,
              title: 'Paparan erupsi belum dapat ditentukan',
              reason: 'Layanan KRB atau laporan gunung tidak dapat dihubungi. Periksa informasi terbaru PVMBG/BPBD.',
            );
            _mapGuideError = null;
          });
        }
      } finally {
        if (mounted && generation == _locationGeneration) {
          setState(() => _mapGuideLoading = false);
        }
      }
      await Future.wait<void>([addressFuture, volcanoFuture]);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locationLoading = false;
        _locationError = 'Lokasi belum dapat dimuat. Periksa izin lokasi dan koneksi lalu coba lagi.';
      });
    }
  }

  void _backToMapStart() {
    _locationGeneration++;
    _routeGeneration++;
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds(const LatLng(-11, 94), const LatLng(6, 141)),
        padding: const EdgeInsets.all(16),
      ),
    );
    setState(() {
      _locationRequested = false;
      _routeConsentGiven = false;
      _locationLoading = false;
      _addressLoading = false;
      _hazardLoading = false;
      _osmLoading = false;
      _gunungLoading = false;
      _routeLoading = false;
      _location = null;
      _address = null;
      _hazards = null;
      _osm = null;
      _route = null;
      _selectedDestination = null;
      _nearbyVolcanoes = const [];
      _locationError = null;
      _addressError = null;
      _hazardError = null;
      _osmError = null;
      _gunungError = null;
      _routeError = null;
    });
  }

  Future<MapAddress?> _loadAddress(
    DeviceCoordinates location,
    int generation,
  ) async {
    try {
      final result = await _repository.lookupAddress(location);
      if (!mounted || generation != _locationGeneration) return null;
      setState(() {
        if (RanahSimulationScope.maybeOf(context)?.isActive != true) {
          updateContactRegion(result.regency, result.province);
        }
        _address = result;
        _addressLoading = false;
      });
      return result;
    } catch (error) {
      if (mounted && generation == _locationGeneration) {
        setState(() {
          _addressError = 'Alamat lokasi belum dapat dimuat dari server.';
          _addressLoading = false;
        });
      }
      return null;
    }
  }

  Future<void> _loadHazards(DeviceCoordinates location, int generation) async {
    try {
      final result = await _repository.analyze(location);
      if (!mounted || generation != _locationGeneration) return;
      setState(() {
        _hazards = result;
        _hazardLoading = false;
      });
    } catch (error) {
      if (mounted && generation == _locationGeneration) {
        setState(() {
          _hazardError = 'Analisis potensi bencana belum dapat dimuat.';
          _hazardLoading = false;
        });
      }
    }
  }

  Future<MapOsmDataset?> _loadOsm(int generation) async {
    try {
      final result = await _repository.loadOsm();
      if (!mounted || generation != _locationGeneration) return null;
      setState(() {
        _osm = result;
        _osmLoading = false;
      });
      return result;
    } catch (error) {
      if (mounted && generation == _locationGeneration) {
        setState(() {
          _osmError = 'Titik kumpul dari OpenStreetMap belum dapat dimuat.';
          _osmLoading = false;
        });
      }
      return null;
    }
  }

  Future<void> _loadVolcanoes(
    int generation,
    Future<MapAddress?> addressFuture,
  ) async {
    try {
      final address = await addressFuture;
      if (!mounted || generation != _locationGeneration) return;
      if (address?.province == null) {
        setState(() {
          _gunungLoading = false;
          _gunungError = 'Provinsi belum dapat dikenali dari data alamat.';
        });
        return;
      }
      final snapshot = await _gunungRepository.syncGunung();
      if (!mounted || generation != _locationGeneration) return;
      final province = address!.province!;
      final matching =
          snapshot.items
              .whereType<Map<String, dynamic>>()
              .where(
                (record) =>
                    _sameProvince(record['provinsi']?.toString(), province),
              )
              .toList()
            ..sort((a, b) {
              final distanceA = _volcanoDistanceKm(a, _location);
              final distanceB = _volcanoDistanceKm(b, _location);
              if (distanceA == null && distanceB != null) return 1;
              if (distanceA != null && distanceB == null) return -1;
              if (distanceA != null && distanceB != null) {
                return distanceA.compareTo(distanceB);
              }
              return (a['nama']?.toString() ?? '').compareTo(
                b['nama']?.toString() ?? '',
              );
            });
      setState(() {
        _nearbyVolcanoes = matching;
        _gunungLoading = false;
      });
    } catch (error) {
      if (mounted && generation == _locationGeneration) {
        setState(() {
          _gunungError = 'Data gunung terdekat belum dapat dimuat.';
          _gunungLoading = false;
        });
      }
    }
  }

  Future<void> _loadSimulatedVolcanoes() async {
    if (_gunungLoading) return;
    setState(() {
      _gunungLoading = true;
      _gunungError = null;
    });
    try {
      List<Map<String, dynamic>> items;
      try {
        items = (await _gunungRepository.syncGunung()).items;
      } catch (_) {
        items = (await _gunungRepository.readGunungCache()).items;
      }
      if (!mounted) return;
      final simulation = RanahSimulationScope.maybeOf(context);
      if (simulation?.isActive != true) return;
      final point = simulation!.simulatedUserPosition;
      final origin = DeviceLocationFix(
        latitude: point.latitude,
        longitude: point.longitude,
        accuracyMeters: 0,
        measuredAt: DateTime.utc(2026),
      );
      final matching =
          items
              .whereType<Map<String, dynamic>>()
              .where(
                (record) => _sameProvince(
                  record['provinsi']?.toString(),
                  RanahSimulationController.province,
                ),
              )
              .toList()
            ..sort((a, b) {
              final distanceA = _volcanoDistanceKm(a, origin);
              final distanceB = _volcanoDistanceKm(b, origin);
              if (distanceA == null && distanceB != null) return 1;
              if (distanceA != null && distanceB == null) return -1;
              if (distanceA != null && distanceB != null) {
                return distanceA.compareTo(distanceB);
              }
              return (a['nama']?.toString() ?? '').compareTo(
                b['nama']?.toString() ?? '',
              );
            });
      setState(() {
        _nearbyVolcanoes = matching;
        _simulatedVolcanoesLoaded = true;
        _gunungLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _gunungError = 'Data gunung terdekat belum dapat dimuat.';
        _simulatedVolcanoesLoaded = true;
        _gunungLoading = false;
      });
    }
  }

  Future<void> _routeToNearestPoint(
    DeviceCoordinates location,
    int generation,
    Future<MapAddress?> addressFuture,
    Future<MapOsmDataset?> osmFuture,
  ) async {
    final results = await Future.wait<Object?>([addressFuture, osmFuture]);
    if (!mounted || generation != _locationGeneration || !_routeConsentGiven) {
      return;
    }
    final address = results[0] as MapAddress?;
    final dataset = results[1] as MapOsmDataset?;
    if (!_isPadang(address?.regency)) {
      _showMessage(
        'Wilayah Kota Padang belum terkonfirmasi; simulasi jalur tidak dijalankan.',
      );
      return;
    }
    final origin = location.point;
    final candidates =
        (dataset?.features ?? const <MapOsmFeature>[])
            .where(
              (feature) =>
                  feature.geometryType == 'Point' && feature.point != null,
            )
            .map(
              (feature) => (
                feature: feature,
                distance: const Distance().as(
                  LengthUnit.Kilometer,
                  origin,
                  feature.point!,
                ),
              ),
            )
            .where((item) => item.distance <= _autoRouteRadiusKm)
            .toList()
          ..sort((a, b) => a.distance.compareTo(b.distance));
    if (candidates.isEmpty) {
      _showMessage(
        'Belum tersedia titik kumpul yang dapat dirutekan di sekitar lokasi Anda.',
      );
      return;
    }
    await _calculateRoute(location, candidates.first.feature, generation);
  }

  Future<void> _calculateRoute(
    DeviceCoordinates location,
    MapOsmFeature destination,
    int locationGeneration,
  ) async {
    if (!_routeConsentGiven || destination.geometryType != 'Point') return;
    final routeGeneration = ++_routeGeneration;
    setState(() {
      _selectedDestination = destination;
      _routeLoading = true;
      _routeError = null;
      _route = null;
    });
    try {
      final route = await _repository.route(location, destination);
      if (!mounted ||
          locationGeneration != _locationGeneration ||
          routeGeneration != _routeGeneration ||
          _location?.latitude != location.latitude ||
          _location?.longitude != location.longitude ||
          route.destinationId != destination.id) {
        return;
      }
      setState(() {
        _route = route;
        _routeLoading = false;
      });
    } catch (error) {
      if (mounted &&
          locationGeneration == _locationGeneration &&
          routeGeneration == _routeGeneration) {
        setState(() {
          _routeError = 'Simulasi rute belum dapat dibuat. Coba lagi atau pilih tujuan lain.';
          _routeLoading = false;
        });
      }
    }
  }

  void _selectDestination(MapOsmFeature feature) {
    setState(() {
      _selectedDestination = feature;
      _route = null;
      _routeError = null;
    });
  }

  // ignore: unused_element
  Future<void> _requestRouteForSelected() async {
    final location = _location;
    final destination = _selectedDestination;
    if (location == null ||
        destination == null ||
        destination.geometryType != 'Point') {
      return;
    }
    if (!_routeConsentGiven) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Kirim koordinat untuk simulasi jalur?'),
          content: const Text(
            'Koordinat lokasi dan tujuan akan diproses oleh server RANAH dan diteruskan ke penyedia layanan rute pejalan kaki. Rute bukan penilaian keselamatan akses.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Setujui dan hitung'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
      _routeConsentGiven = true;
    }
    await _calculateRoute(
      DeviceCoordinates(
        latitude: location.latitude,
        longitude: location.longitude,
      ),
      destination,
      _locationGeneration,
    );
  }

  Future<void> _retryAddress() async {
    final fix = _location;
    if (fix == null) return;
    setState(() {
      _addressLoading = true;
      _addressError = null;
    });
    final generation = _locationGeneration;
    final address = await _loadAddress(
      DeviceCoordinates(latitude: fix.latitude, longitude: fix.longitude),
      generation,
    );
    if (address != null) {
      unawaited(_loadVolcanoes(generation, Future.value(address)));
    }
  }

  // ignore: unused_element
  Future<void> _retryHazards() async {
    final fix = _location;
    if (fix == null) return;
    setState(() {
      _hazardLoading = true;
      _hazardError = null;
    });
    await _loadHazards(
      DeviceCoordinates(latitude: fix.latitude, longitude: fix.longitude),
      _locationGeneration,
    );
  }

  // ignore: unused_element
  Future<void> _retryOsm() async {
    if (_location == null) return;
    setState(() {
      _osmLoading = true;
      _osmError = null;
    });
    final dataset = await _loadOsm(_locationGeneration);
    if (dataset != null && _routeConsentGiven && _address != null) {
      await _routeToNearestPoint(
        DeviceCoordinates(
          latitude: _location!.latitude,
          longitude: _location!.longitude,
        ),
        _locationGeneration,
        Future.value(_address),
        Future.value(dataset),
      );
    }
  }

  Future<void> _retryVolcanoes() async {
    if (_location == null) return;
    setState(() {
      _gunungLoading = true;
      _gunungError = null;
    });
    await _loadVolcanoes(_locationGeneration, Future.value(_address));
  }

  // ignore: unused_element
  Future<void> _retryRoute() async {
    final location = _location;
    final destination = _selectedDestination;
    if (location == null || destination == null) return;
    if (!_routeConsentGiven) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Kirim koordinat untuk simulasi jalur?'),
          content: const Text(
            'Koordinat lokasi dan titik tujuan dikirim melalui server RANAH ke penyedia layanan rute pejalan kaki. Tujuan dan keamanan akses belum diverifikasi.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Setujui dan hitung'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
      _routeConsentGiven = true;
    }
    await _calculateRoute(
      DeviceCoordinates(
        latitude: location.latitude,
        longitude: location.longitude,
      ),
      destination,
      _locationGeneration,
    );
  }

  bool _sameProvince(String? first, String second) {
    String normalize(String value) => value
        .toLowerCase()
        .replaceFirst(RegExp(r'^(provinsi|province)\s+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return first != null && normalize(first) == normalize(second);
  }

  bool _isPadang(String? regency) {
    final value = regency
        ?.toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return value == 'padang' || value == 'kota padang';
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }
}

class _MapBackButton extends StatelessWidget {
  const _MapBackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.arrow_back_rounded, size: 17),
        label: const Text('Kembali'),
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.textPrimary,
          backgroundColor: Colors.transparent,
          minimumSize: const Size(0, AppSizes.minimumTapTarget),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          side: BorderSide(color: tokens.lineStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
          textStyle: AppTypography.label.copyWith(
            color: tokens.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ActivityReportHeading extends StatelessWidget {
  const _ActivityReportHeading({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Ink(
            height: AppSizes.minimumTapTarget,
            decoration: BoxDecoration(
              color: tokens.accent,
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Center(
              child: Text(
                'Laporan Aktivitas Gunung',
                style: TextStyle(
                  color: tokens.onAccent,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MapTitlePanel extends StatelessWidget {
  const _MapTitlePanel();

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return AppPageBanner(
      icon: Icons.landscape_outlined,
      eyebrow: 'PETA DAN KESIAPSIAGAAN',
      title: 'Peta dan Siaga Erupsi',
      subtitle: 'Gunung api dan panduan sesuai lokasi',
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      iconSize: 42,
      iconGap: AppSpacing.md,
      eyebrowStyle: TextStyle(
        color: tokens.accent,
        fontSize: 13,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.1,
      ),
      titleStyle: TextStyle(
        color: tokens.textPrimary,
        fontSize: 21,
        height: 1.1,
        fontWeight: FontWeight.w800,
      ),
      subtitleStyle: TextStyle(color: tokens.textSecondary, fontSize: 13),
    );
  }
}

class _InteractiveMobileMap extends StatelessWidget {
  const _InteractiveMobileMap({
    required this.controller,
    required this.statuses,
    required this.location,
    required this.features,
    required this.route,
    required this.selectedDestinationId,
    required this.onSelectDestination,
    required this.onVolcanoTap,
    required this.tilesEnabled,
    this.simulationPoint,
    this.onTap,
    super.key,
  });

  final MapController controller;
  final Map<String, String?> statuses;
  final DeviceLocationFix? location;
  final List<MapOsmFeature> features;
  final WalkingRoute? route;
  final String? selectedDestinationId;
  final ValueChanged<MapOsmFeature> onSelectDestination;
  final ValueChanged<VolcanoReference> onVolcanoTap;
  final bool tilesEnabled;
  final LatLng? simulationPoint;
  final void Function(TapPosition, LatLng)? onTap;

  @override
  Widget build(BuildContext context) {
    final session = RanahSimulationScope.maybeOf(context);
    final active = session?.isActive == true;
    final deviceCenter = location == null
        ? null
        : LatLng(location!.latitude, location!.longitude);
    final point = simulationPoint;
    final center = point != null
        ? LatLng(point.latitude, point.longitude)
        : deviceCenter ??
              (onTap != null
                  ? const LatLng(-0.38, 100.47)
                  : const LatLng(-2.5, 118));
    final hasFocus = point != null || deviceCenter != null;
    final polygons = features
        .where(
          (feature) =>
              feature.geometryType == 'Polygon' && feature.rings.isNotEmpty,
        )
        .toList();
    final points = features
        .where(
          (feature) => feature.geometryType == 'Point' && feature.point != null,
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 310,
          child: ClipRect(
            child: FlutterMap(
              key: ValueKey(active),
              mapController: controller,
              options: MapOptions(
                initialCenter: active ? session!.simulatedUserPosition : center,
                initialCameraFit: active || hasFocus || onTap != null
                    ? null
                    : CameraFit.bounds(
                        bounds: LatLngBounds(
                          const LatLng(-11, 94),
                          const LatLng(6, 141),
                        ),
                        padding: const EdgeInsets.all(16),
                      ),
                initialZoom: active
                    ? 11
                    : hasFocus
                    ? 10
                    : (onTap != null ? 10 : 4.2),
                minZoom: 2,
                maxZoom: 18,
                onTap:
                    onTap ??
                    (active ? (_, point) => session!.select(point) : null),
              ),
              children: [
                if (tilesEnabled)
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.ranah_mobile',
                    maxNativeZoom: 19,
                  ),
                if (polygons.isNotEmpty)
                  PolygonLayer(
                    polygons: [
                      for (final polygon in polygons)
                        Polygon(
                          points: polygon.rings.first,
                          holePointsList: polygon.rings.length > 1
                              ? polygon.rings.skip(1).toList()
                              : null,
                          color: const Color(0x5537B7C7),
                          borderColor: const Color(0xFF51D1D4),
                          borderStrokeWidth: 2,
                        ),
                    ],
                  ),
                if (route != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: route!.coordinates,
                        color: const Color(0xFFFFD166),
                        strokeWidth: 5,
                      ),
                    ],
                  ),
                Builder(
                  builder: (context) {
                    final size =
                        (46 * (1 + (MapCamera.of(context).zoom - 4) * .1))
                            .clamp(46.0, 96.0);
                    return MarkerLayer(
                      markers: [
                        // Reported level only; no KRB overlay.
                        for (final volcano in volcanoReferences.values)
                          Marker(
                            point: LatLng(volcano.latitude, volcano.longitude),
                            width: size + 6,
                            height: size + 10,
                            child: Tooltip(
                              key: ValueKey(
                                'overview-volcano-${normalizeVolcanoName(volcano.name)}',
                              ),
                              message:
                                  'Gunung ${volcano.name} · ${statuses[normalizeVolcanoName(volcano.name)] ?? 'Status belum tersedia'}',
                              triggerMode: TooltipTriggerMode.manual,
                              child: Semantics(
                                label: 'Gunung ${volcano.name}',
                                button: true,
                                image: true,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => onVolcanoTap(volcano),
                                  child: Icon(
                                    Icons.terrain,
                                    color: eruptionActivityColor(
                                      statuses[normalizeVolcanoName(
                                        volcano.name,
                                      )],
                                    ),
                                    size: size,
                                    shadows: const [
                                      Shadow(
                                        color: Colors.white,
                                        blurRadius: 3,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        for (final feature in points)
                          Marker(
                            point: feature.point!,
                            width: 48,
                            height: 56,
                            child: Semantics(
                              button: true,
                              label:
                                  '${feature.name ?? 'Titik referensi'}, ${feature.status}',
                              child: GestureDetector(
                                onTap: () => onSelectDestination(feature),
                                child: Icon(
                                  Icons.location_on,
                                  color: selectedDestinationId == feature.id
                                      ? const Color(0xFFFFD166)
                                      : const Color(0xFF59D1D4),
                                  size: 42,
                                ),
                              ),
                            ),
                          ),
                        if (!active && location != null)
                          Marker(
                            point: LatLng(
                              location!.latitude,
                              location!.longitude,
                            ),
                            width: 48,
                            height: 56,
                            child: const Icon(
                              Icons.my_location,
                              color: Color(0xFF69E3A5),
                              size: 38,
                            ),
                          ),
                        if (simulationPoint != null)
                          Marker(
                            point: LatLng(
                              simulationPoint!.latitude,
                              simulationPoint!.longitude,
                            ),
                            width: 48,
                            height: 56,
                            child: Semantics(
                              label: 'Lokasi manual',
                              child: const Icon(
                                Icons.touch_app_rounded,
                                key: ValueKey('simulation-point-marker'),
                                color: Color(0xFFFFB020),
                                size: 38,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                if (active) SimulationRoadLayer(controller: session!),
                RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution(
                      '© OpenStreetMap contributors',
                      onTap: () => launchUrl(
                        Uri.parse('https://www.openstreetmap.org/copyright'),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
          child: Text(
            'Peta dasar memerlukan internet · Referensi OSM belum diverifikasi sebagai fasilitas evakuasi.',
            style: TextStyle(color: context.ranah.textMuted, fontSize: 11),
          ),
        ),
      ],
    );
  }
}

Color _volcanoColor(String? status) {
  final level = RegExp(
    r'^\s*Level\s+(IV|III|II|I)\b',
    caseSensitive: false,
  ).firstMatch(status ?? '')?.group(1)?.toUpperCase();
  return switch (level) {
    'I' => const Color(0xFF36C78B),
    'II' => const Color(0xFFF2C94C),
    'III' => const Color(0xFFF2994A),
    'IV' => const Color(0xFFEB5757),
    _ => const Color(0xFF9AA7B5),
  };
}

double? _volcanoDistanceKm(
  Map<String, dynamic> record,
  DeviceLocationFix? location,
) {
  if (location == null ||
      record['status_validasi_koordinat']?.toString().toLowerCase() !=
          'terverifikasi') {
    return null;
  }
  final latitude = double.tryParse(record['latitude']?.toString() ?? '');
  final longitude = double.tryParse(record['longitude']?.toString() ?? '');
  if (latitude == null ||
      longitude == null ||
      !latitude.isFinite ||
      !longitude.isFinite ||
      latitude < -90 ||
      latitude > 90 ||
      longitude < -180 ||
      longitude > 180) {
    return null;
  }
  return const Distance().as(
    LengthUnit.Kilometer,
    location.point,
    LatLng(latitude, longitude),
  );
}

String _formatMapTime(DateTime? date) {
  if (date == null) return 'waktu analisis tidak tersedia';
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

IconData _hazardIcon(String status) => switch (status) {
  'hasil_tersedia' || 'klasifikasi_belum_diverifikasi' => Icons.info_outline,
  'layanan_bermasalah' || 'layanan_gagal' => Icons.cloud_off_outlined,
  'titik_di_luar_cakupan' || 'di_luar_cakupan_layer' => Icons.help_outline,
  _ => Icons.info_outline,
};

String _hazardStatusLabel(String status) => switch (status) {
  'hasil_tersedia' => 'Ada fitur data yang beririsan; bukan peringatan aktif.',
  'klasifikasi_belum_diverifikasi' =>
    'Data tersedia; klasifikasi belum diverifikasi.',
  'no_data' => 'Data untuk lokasi ini tidak ditemukan; bukan bukti aman.',
  'titik_di_luar_cakupan' ||
  'di_luar_cakupan_layer' => 'Di luar cakupan data yang diperiksa.',
  'layanan_bermasalah' || 'layanan_gagal' => 'Layanan data gagal dimuat.',
  'belum_dapat_ditentukan' ||
  'analisis_tidak_dapat_ditentukan' => 'Belum dapat dipastikan.',
  _ => 'Status belum dapat ditafsirkan.',
};

// ignore: unused_element
class _MapLevelLegend extends StatelessWidget {
  const _MapLevelLegend();

  static const levels = <({String label, Color color})>[
    (label: 'Level I · Normal', color: AppColors.normal),
    (label: 'Level II · Waspada', color: AppColors.warning),
    (label: 'Level III · Siaga', color: AppColors.watch),
    (label: 'Level IV · Awas', color: AppColors.danger),
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return AppCardSurface(
      variant: AppCardVariant.information,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Arti Level Aktivitas',
            style: AppTypography.bodyLarge.copyWith(
              color: tokens.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = constraints.maxWidth < 340
                  ? constraints.maxWidth
                  : (constraints.maxWidth - AppSpacing.md) / 2;
              return Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final level in levels)
                    SizedBox(
                      width: itemWidth,
                      child: Row(
                        children: [
                          Icon(
                            Icons.circle,
                            size: AppSizes.iconSmall,
                            color: level.color,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              level.label,
                              softWrap: true,
                              style: AppTypography.bodyCompact.copyWith(
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Legenda ini menjelaskan kategori level, bukan status gunung tertentu.',
            style: AppTypography.caption.copyWith(color: tokens.textMuted),
          ),
        ],
      ),
    );
  }
}

class _LocationAction extends StatelessWidget {
  const _LocationAction({required this.onTap, required this.loading});
  final VoidCallback onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Material(
        color: tokens.surfaceRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: tokens.lineStrong),
        ),
        elevation: tokens.blend(2, 0),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: loading ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
            child: Row(
              children: [
                if (loading)
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: Padding(
                      padding: const EdgeInsets.all(9),
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: tokens.accent,
                      ),
                    ),
                  )
                else
                  Icon(Icons.location_on, size: 42, color: tokens.accent),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loading ? 'Mencari lokasi...' : 'Temukan Lokasi Saya',
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Lihat gunung terdekat dan rekomendasi erupsi sesuai lokasi.',
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontSize: 13,
                          height: 1.25,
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
    );
  }
}

class _LocationSummary extends StatelessWidget {
  const _LocationSummary({
    required this.location,
    required this.address,
    required this.locationLoading,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.locationError,
  });
  final DeviceLocationFix? location;
  final MapAddress? address;
  final bool locationLoading;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final String? locationError;

  @override
  Widget build(BuildContext context) {
    final simulation = RanahSimulationScope.maybeOf(context);
    final active = simulation?.isActive == true;
    final point = location;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: _InfoPanel(
        icon: Icons.my_location_rounded,
        title: active ? 'Lokasi saat ini · SIMULASI' : 'Lokasi saat ini',
        detail: active
            ? '${simulation!.simulatedAddress}\n'
                  '${RanahSimulationController.locationLabel} · '
                  '${point?.latitude.toStringAsFixed(5) ?? '-'}, '
                  '${point?.longitude.toStringAsFixed(5) ?? '-'}'
            : point == null
            ? locationLoading
                  ? 'Mencari lokasi perangkat...'
                  : locationError ?? 'Tekan Temukan Lokasi Saya untuk meminta posisi perangkat.'
            : '${loading ? 'Memuat alamat...' : address?.shortLabel ?? error ?? 'Alamat belum tersedia.'}\nPerkiraan lokasi: ±${point.accuracyMeters.round()} m',
        action:
            !active &&
                (locationError != null || (point != null && error != null))
            ? _retryButton(context, onRetry)
            : null,
      ),
    );
  }
}

class _MapSectionHeading extends StatelessWidget {
  const _MapSectionHeading({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: tokens.accentSoft,
            borderRadius: BorderRadius.circular(AppRadii.control),
            border: Border.all(color: tokens.lineStrong),
          ),
          child: Icon(icon, color: tokens.accent, size: 21),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: tokens.textSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 4), trailing!],
      ],
    );
  }
}

// ignore: unused_element
class _RoutePanel extends StatelessWidget {
  const _RoutePanel({
    required this.route,
    required this.destination,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onStart,
  });
  final WalkingRoute? route;
  final MapOsmFeature? destination;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _MapSectionHeading(
            icon: Icons.alt_route_rounded,
            title: 'Simulasi Rute',
            subtitle: 'Bukan jalur evakuasi resmi',
          ),
          const SizedBox(height: 8),
          _InfoPanel(
            icon: Icons.alt_route_rounded,
            title: route != null
                ? route!.destinationName ??
                      destination?.name ??
                      'Simulasi rute tersedia'
                : 'Referensi OSM ditampilkan pada peta.',
            detail: route != null
                ? '${(route!.distanceMeters / 1000).toStringAsFixed(2)} km${route!.durationSeconds == null ? '' : ' · sekitar ${(route!.durationSeconds! / 60).ceil()} menit'}\n${route!.warning}'
                : loading
                ? 'Menghitung rute pejalan kaki melalui Laravel...'
                : error ??
                      (destination == null
                          ? 'Fitur yang terlihat belum diverifikasi sebagai fasilitas evakuasi atau titik aman tsunami. Pilih marker Point untuk menghitung simulasi rute.'
                          : '${destination!.name ?? 'Titik referensi OSM'} · ${destination!.status}'),
            action: loading
                ? const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: LinearProgressIndicator(),
                  )
                : error != null
                ? _retryButton(context, onRetry)
                : destination?.geometryType == 'Point' && route == null
                ? TextButton.icon(
                    onPressed: onStart,
                    icon: const Icon(Icons.directions_walk),
                    label: const Text('Tampilkan simulasi rute'),
                    style: TextButton.styleFrom(
                      foregroundColor: context.ranah.accent,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

class _NearbyVolcanoPanel extends StatelessWidget {
  const _NearbyVolcanoPanel({
    required this.items,
    required this.province,
    required this.location,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onOpenReport,
    required this.onOpenActivity,
  });
  final List<Map<String, dynamic>> items;
  final String? province;
  final DeviceLocationFix? location;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final ValueChanged<Map<String, dynamic>>? onOpenReport;
  final VoidCallback? onOpenActivity;

  @override
  Widget build(BuildContext context) {
    final normalizedProvince = province?.trim();
    final simulated = RanahSimulationScope.maybeOf(context)?.isActive == true;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MapSectionHeading(
            icon: Icons.landscape_outlined,
            title: 'Gunung Aktif Sekitar',
            subtitle: normalizedProvince == null || normalizedProvince.isEmpty
                ? 'Provinsi belum dikenali'
                : 'Provinsi $normalizedProvince${simulated ? ' (Simulasi)' : ''}',
            trailing: TextButton(
              onPressed: onOpenActivity,
              style: TextButton.styleFrom(
                foregroundColor: context.ranah.accent,
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
              child: const Text('Lihat daftar'),
            ),
          ),
          if (loading || error != null || items.isEmpty) ...[
            const SizedBox(height: 8),
            _InfoPanel(
              icon: loading ? Icons.hourglass_top : Icons.landscape_rounded,
              title: loading
                  ? 'Memuat daftar gunung...'
                  : error != null
                  ? 'Daftar gunung belum dapat dimuat.'
                  : 'Belum ada data gunung untuk wilayah ini.',
              detail: loading
                  ? 'Mohon tunggu.'
                  : simulated
                  ? error ?? 'Data gunung Sumatera Barat untuk simulasi belum tersedia.'
                  : error ?? 'Daftar akan tampil setelah provinsi lokasi berhasil dikenali.',
            ),
          ],
          if (error != null)
            Align(
              alignment: Alignment.centerLeft,
              child: _retryButton(context, onRetry),
            ),
          for (final item in items.take(5))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _NearbyVolcanoCard(
                item: item,
                location: location,
                onTap: item['id'] != null && onOpenReport != null
                    ? () => onOpenReport!(item)
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _NearbyVolcanoCard extends StatelessWidget {
  const _NearbyVolcanoCard({
    required this.item,
    required this.location,
    this.onTap,
  });

  final Map<String, dynamic> item;
  final DeviceLocationFix? location;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final status = item['status_aktivitas']?.toString().trim();
    final statusLabel = status == null || status.isEmpty
        ? 'Status belum tersedia'
        : status;
    final statusColor = _volcanoColor(status);
    final region = [item['kabupaten'], item['provinsi']]
        .where((value) => value != null && value.toString().trim().isNotEmpty)
        .map((value) => value.toString().trim())
        .join(', ');
    final distanceKm = _volcanoDistanceKm(item, location);
    final retrievedAt = DateTime.tryParse(
      item['waktu_pengambilan']?.toString() ?? '',
    );
    final radius = BorderRadius.circular(AppRadii.card);

    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: radius,
        border: Border.all(color: statusColor.withValues(alpha: .72)),
        boxShadow: tokens.elevation,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: statusColor.withValues(alpha: .2),
                  child: Icon(Icons.landscape_outlined, color: statusColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['nama']?.toString() ?? 'Gunung api',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (region.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          region,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const SizedBox(height: 3),
                      Text(
                        distanceKm == null
                            ? 'Jarak tidak ditampilkan: koordinat belum terverifikasi.'
                            : 'Jarak garis lurus: ${distanceKm.toStringAsFixed(1)} km',
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Status tercatat: $statusLabel',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (retrievedAt != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Data diambil: ${_formatMapTime(retrievedAt)}',
                          style: TextStyle(
                            color: tokens.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.open_in_new, color: tokens.textSecondary),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ignore: unused_element
class _HazardPanel extends StatelessWidget {
  const _HazardPanel({
    required this.result,
    required this.loading,
    required this.error,
    required this.onRetry,
  });
  final MapHazardResult? result;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _MapSectionHeading(
            icon: Icons.monitor_heart_outlined,
            title: 'Potensi Bencana di Lokasi',
            subtitle: 'Analisis data geospasial tersedia atas permintaan',
          ),
          const SizedBox(height: 6),
          const Text(
            'Analisis ini mengkaji data bahaya wilayah, bukan peringatan real-time atau pernyataan lokasi aman.',
            style: TextStyle(
              color: Color(0xFFD1DCE9),
              fontSize: 12,
              height: 1.35,
            ),
          ),
          if (loading) ...[
            const SizedBox(height: 8),
            const _InfoPanel(
              icon: Icons.hourglass_top_rounded,
              title: 'Menganalisis potensi bencana...',
              detail: 'Menunggu hasil untuk koordinat lokasi yang dipilih.',
            ),
          ],
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _InfoPanel(
                icon: Icons.cloud_off_outlined,
                title: 'Analisis belum dapat dimuat.',
                detail: error!,
                action: _retryButton(context, onRetry),
              ),
            ),
          if (result != null)
            for (final item in result!.items)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _HazardResultCard(item: item),
              ),
          if (result == null && !loading && error == null) ...[
            const SizedBox(height: 8),
            const _InfoPanel(
              icon: Icons.info_outline_rounded,
              title: 'Analisis belum dijalankan.',
              detail: 'Temukan lokasi untuk meminta analisis data bahaya.',
            ),
          ],
        ],
      ),
    );
  }
}

class _HazardResultCard extends StatelessWidget {
  const _HazardResultCard({required this.item});

  final MapHazardItem item;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final color = switch (item.status) {
      'hasil_tersedia' => tokens.infoText,
      'layanan_bermasalah' || 'layanan_gagal' => tokens.eruptionText,
      'titik_di_luar_cakupan' || 'di_luar_cakupan_layer' => tokens.textMuted,
      _ => tokens.warningText,
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: color.withValues(alpha: .58)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_hazardIcon(item.status), color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.name,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            _hazardStatusShort(item.status),
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_hazardStatusLabel(item.status)}\n${item.explanation}',
            style: TextStyle(
              color: tokens.textSecondary,
              fontSize: 13,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

String _hazardStatusShort(String status) => switch (status) {
  'hasil_tersedia' => 'DATA TERSEDIA',
  'klasifikasi_belum_diverifikasi' => 'KLASIFIKASI BELUM DIVERIFIKASI',
  'no_data' => 'BELUM DAPAT DIPASTIKAN',
  'titik_di_luar_cakupan' || 'di_luar_cakupan_layer' => 'DI LUAR CAKUPAN',
  'layanan_bermasalah' ||
  'layanan_gagal' => 'DATA SEMENTARA TIDAK DAPAT DIMUAT',
  _ => 'BELUM DAPAT DIPASTIKAN',
};

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return AppCardSurface(
      variant: AppCardVariant.information,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: tokens.accentSoft,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: tokens.accent, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  detail,
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: 13,
                    height: 1.3,
                  ),
                ),
                ?action,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Widget _retryButton(BuildContext context, VoidCallback onRetry) =>
    TextButton.icon(
      onPressed: onRetry,
      icon: const Icon(Icons.refresh_rounded, size: 18),
      label: const Text('Coba lagi'),
      style: TextButton.styleFrom(
        foregroundColor: context.ranah.accent,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );

// ignore: unused_element
class _MapSourceNote extends StatelessWidget {
  const _MapSourceNote({
    required this.osm,
    required this.osmLoading,
    required this.osmError,
    required this.onRetry,
  });
  final MapOsmDataset? osm;
  final bool osmLoading;
  final String? osmError;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _InfoPanel(
            icon: Icons.alt_route_rounded,
            title: osmError == null
                ? 'Referensi OSM ditampilkan pada peta.'
                : 'Referensi OSM belum dapat dimuat.',
            detail: osmLoading
                ? 'Memuat referensi OpenStreetMap...'
                : osmError ??
                      '${osm?.features.length ?? 0} fitur terlihat. Belum diverifikasi sebagai fasilitas evakuasi dan bukan pernyataan titik aman tsunami.',
            action: osmError != null
                ? _retryButton(context, onRetry)
                : TextButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse('https://www.openstreetmap.org/copyright'),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('Detail sumber OSM'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.bannerEyebrow,
                    ),
                  ),
          ),
          const SizedBox(height: 6),
          Text(
            'Simulasi rute bukan arahan evakuasi operasional. Ikuti informasi BPBD dan PVMBG.',
            textAlign: TextAlign.start,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: const Color(0xFFB9D2E1)),
          ),
        ],
      ),
    );
  }
}
