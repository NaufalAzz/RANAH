import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../models/gunung_data.dart';
import '../data/emergency_contacts.dart';
import '../services/administrative_area_lookup.dart';
import '../services/browser_geolocation.dart';
import '../services/hazard_analysis_repository.dart';
import '../services/osm_assembly_point_repository.dart';
import '../services/route_simulation_repository.dart';
import '../theme/ranah_theme.dart';
import '../widgets/ranah_full_width_title_background.dart';
import '../widgets/ranah_header.dart';

typedef BrowserLocationReader = Future<BrowserLocation> Function();
typedef MapOsmReferenceLoader = Future<OsmAssemblyPointDataset> Function();

const _maximumAutomaticRouteDistanceKm = 10.0;

class MapPage extends StatefulWidget {
  const MapPage({
    required this.onActivityTap,
    required this.currentLocation,
    required this.currentArea,
    required this.onLocationChanged,
    required this.onAreaChanged,
    required this.gunung,
    required this.gunungLoading,
    required this.gunungError,
    required this.onRetryGunung,
    required this.onOpenReport,
    this.onOpenEvacuation,
    this.locationReader = readBrowserLocation,
    this.areaLookup = lookupBrowserAdministrativeArea,
    this.hazardAnalysisRepository,
    this.osmRepository,
    this.osmLoader,
    this.routeSimulationRepository,
    this.volcanoLoader,
    this.reportLoader,
    this.tilesEnabled = true,
    super.key,
  });

  final Future<List<GunungRecord>> Function()? volcanoLoader;
  final Future<GunungDetailRecord> Function(int id)? reportLoader;
  final VoidCallback onActivityTap;
  final BrowserLocation? currentLocation;
  final BrowserAdministrativeArea? currentArea;
  final ValueChanged<BrowserLocation?> onLocationChanged;
  final ValueChanged<BrowserAdministrativeArea?> onAreaChanged;
  final List<GunungRecord> gunung;
  final bool gunungLoading;
  final String? gunungError;
  final VoidCallback onRetryGunung;
  final ValueChanged<GunungRecord> onOpenReport;
  final VoidCallback? onOpenEvacuation;
  final BrowserLocationReader locationReader;
  final AdministrativeAreaLookup areaLookup;
  final HazardAnalysisRepository? hazardAnalysisRepository;
  final OsmAssemblyPointRepository? osmRepository;
  final MapOsmReferenceLoader? osmLoader;
  final RouteSimulationRepository? routeSimulationRepository;
  final bool tilesEnabled;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  bool _locationLoading = false;
  bool _mapGuideLoading = false;
  SiagaGuide? _mapGuide;
  EruptionAssessment? _mapAssessment;
  String? _mapGuideError;
  bool _routingConsentGranted = false;
  BrowserLocation? _simulationPoint;
  bool _simulationMode = false;
  bool _simulationAnalyzing = false;
  EruptionAssessment? _simulationAssessment;
  SiagaGuide? _simulationGuide;
  String? _simulationError;
  bool _areaLoading = false;
  String? _areaError;
  bool _analysisLoading = false;
  String? _analysisError;
  HazardAnalysisResult? _analysisResult;
  late final HazardAnalysisRepository _hazardRepository;
  late final bool _ownsHazardRepository;
  OsmAssemblyPointRepository? _ownedOsmRepository;
  bool _ownsOsmRepository = false;
  // ignore: unused_field
  bool _osmLoading = false;
  // ignore: unused_field
  String? _osmError;
  OsmAssemblyPointDataset? _osmDataset;
  Future<OsmAssemblyPointDataset?>? _osmLoadFuture;
  OsmAssemblyPoint? _selectedOsmFeature;
  late final RouteSimulationRepository _routeRepository;
  late final bool _ownsRouteRepository;
  // ignore: unused_field
  RouteSimulationResult? _routeResult;
  // ignore: unused_field
  String? _routeError;
  // ignore: unused_field
  bool _routeLoading = false;
  int _routeRequestGeneration = 0;
  int _requestGeneration = 0;
  int _simulationRequest = 0;
  BrowserLocation? _pendingLocationUpdate;
  String? _areaResolvedKey;
  String? _hazardResolvedKey;

  @override
  void initState() {
    super.initState();
    _ownsHazardRepository = widget.hazardAnalysisRepository == null;
    _hazardRepository =
        widget.hazardAnalysisRepository ?? HazardAnalysisRepository();
    _ownsRouteRepository = widget.routeSimulationRepository == null;
    _routeRepository =
        widget.routeSimulationRepository ?? RouteSimulationRepository();
    _ownsOsmRepository =
        widget.osmRepository == null && widget.osmLoader == null;
    if (_ownsOsmRepository) {
      _ownedOsmRepository = OsmAssemblyPointRepository();
    }
    if (widget.currentLocation != null) {
      unawaited(_loadOsmReferences());
    }
  }

  @override
  void didUpdateWidget(covariant MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldLocation = oldWidget.currentLocation;
    final newLocation = widget.currentLocation;
    var locationWasSetByCurrentAction = false;
    if (oldLocation?.latitude != newLocation?.latitude ||
        oldLocation?.longitude != newLocation?.longitude) {
      final expected = _pendingLocationUpdate;
      if (expected != null && _sameCoordinates(expected, newLocation)) {
        locationWasSetByCurrentAction = true;
        _pendingLocationUpdate = null;
      } else {
        _routeRequestGeneration++;
        // ignore: unused_field
        _routeResult = null;
        // ignore: unused_field
        _routeError = null;
        _routeLoading = false;
        _pendingLocationUpdate = null;
        _requestGeneration++;
        _areaLoading = false;
        _areaError = null;
        _analysisResult = null;
        _analysisError = null;
        _analysisLoading = false;
        _areaResolvedKey = null;
        _hazardResolvedKey = null;
      }
    }
    if (oldLocation == null &&
        newLocation != null &&
        !locationWasSetByCurrentAction) {
      unawaited(_loadOsmReferences());
    }
  }

  bool _openingOverviewReport = false;
  List<GunungRecord> _overviewRecords = const [];

  Future<void> _openOverviewReport(VolcanoReference reference) async {
    if (_openingOverviewReport) return;
    _openingOverviewReport = true;
    try {
      final key = normalizeVolcanoName(reference.name);
      List<GunungRecord> matching(List<GunungRecord> records) => records
          .where((record) => normalizeVolcanoName(record.nama) == key)
          .toList();
      var matches = matching(
        widget.gunung.isNotEmpty ? widget.gunung : _overviewRecords,
      );
      if (matches.isEmpty && widget.volcanoLoader != null) {
        _overviewRecords = await widget.volcanoLoader!();
        if (!mounted) return;
        matches = matching(_overviewRecords);
      }
      if (matches.length == 1) {
        widget.onOpenReport(matches.single);
        return;
      }
      throw StateError('No unique matching server record');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Laporan ${reference.name} belum dapat ditemukan. Perbarui data gunung lalu coba lagi.',
          ),
          action: SnackBarAction(
            label: 'Perbarui',
            onPressed: widget.onRetryGunung,
          ),
        ),
      );
    } finally {
      _openingOverviewReport = false;
    }
  }

  Future<SiagaGuide> _loadSiagaGuide(String name) async {
    final records = widget.gunung.isNotEmpty
        ? widget.gunung
        : _overviewRecords.isNotEmpty
        ? _overviewRecords
        : await widget.volcanoLoader?.call() ?? <GunungRecord>[];
    final matches = records
        .where(
          (r) => normalizeVolcanoName(r.nama) == normalizeVolcanoName(name),
        )
        .toList();
    if (matches.length != 1 || widget.reportLoader == null) {
      throw StateError('Laporan tidak ditemukan.');
    }
    _overviewRecords = records;
    final detail = await widget.reportLoader!(matches.single.id);
    if (detail.gunung.id != matches.single.id ||
        normalizeVolcanoName(detail.gunung.nama) !=
            normalizeVolcanoName(name)) {
      throw const FormatException('Identitas laporan tidak cocok.');
    }
    final officialReports = detail.laporan.where(
      (report) =>
          (report.gunungId == null || report.gunungId == detail.gunung.id) &&
          report.sumber?.trim().toLowerCase() == 'magma indonesia',
    );
    final report = officialReports.isEmpty ? null : officialReports.first;
    return SiagaGuide(
      id: detail.gunung.id,
      name: volcanoReference(name)!.name,
      status:
          mounted &&
              RanahSimulationScope.maybeOf(context)?.isActive == true &&
              RanahSimulationScope.maybeOf(context)!.matches(name)
          ? RanahSimulationController.status
          : detail.gunung.statusAktivitas ?? 'Belum tersedia',
      recommendation: report?.rekomendasi,
      period: [
        report?.periodeMulai,
        report?.periodeSelesai,
        report?.periodeWaktu,
      ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
      retrievedAt: report?.waktuPengambilan ?? detail.gunung.waktuPengambilan,
      source:
          report?.sumber ?? detail.gunung.sumberData ?? 'Sumber belum tersedia',
    );
  }

  void _openSiagaPreview() {
    final location = widget.currentLocation;
    final simulation = RanahSimulationScope.maybeOf(context);
    final active = simulation?.isActive == true;
    final simulatedPoint = active ? simulation!.simulatedUserPosition : null;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SiagaLocationPage(
          autoLocate: true,
          initialAssessment: active
              ? simulation!.simulatedAssessment
              : _mapAssessment,
          initialLocation: simulatedPoint != null
              ? SiagaLocation(
                  simulatedPoint.latitude,
                  simulatedPoint.longitude,
                  null,
                )
              : location == null
              ? null
              : SiagaLocation(
                  location.latitude,
                  location.longitude,
                  location.accuracyMeters,
                ),
          readLocation: () async {
            final fix = active ? simulation!.simulatedUserPosition : null;
            final point = fix == null
                ? await widget.locationReader()
                : BrowserLocation(
                    latitude: fix.latitude,
                    longitude: fix.longitude,
                  );
            return SiagaLocation(
              point.latitude,
              point.longitude,
              point.accuracyMeters,
            );
          },
          loadGuide: _loadSiagaGuide,
          onOpenReport: (guide) {
            Navigator.of(context).pop();
            widget.onOpenReport(GunungRecord(id: guide.id, nama: guide.name));
          },
          contacts: [
            for (final contact in emergencyContacts.take(3))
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

  void _enableSimulationMode() {
    _simulationRequest++;
    setState(() {
      _simulationMode = true;
      _simulationPoint = null;
      _simulationAnalyzing = false;
      _simulationAssessment = null;
      _simulationGuide = null;
      _simulationError = null;
      _routingConsentGranted = false;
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
      _routingConsentGranted = false;
    });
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
            final fix = await widget.locationReader();
            return SiagaLocation(
              fix.latitude,
              fix.longitude,
              fix.accuracyMeters,
            );
          },
          loadGuide: _loadSiagaGuide,
          onOpenReport: (guide) {
            Navigator.of(context).pop();
            widget.onOpenReport(GunungRecord(id: guide.id, nama: guide.name));
          },
          contacts: [
            for (final contact in emergencyContacts.take(3))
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

  Future<void> _analyzeSimulationPoint(BrowserLocation point) async {
    final request = ++_simulationRequest;
    setState(() {
      _simulationAnalyzing = true;
      _simulationAssessment = null;
      _simulationGuide = null;
      _simulationError = null;
    });
    try {
      final spatial = await _hazardRepository
          .analyze(latitude: point.latitude, longitude: point.longitude)
          .timeout(const Duration(seconds: 40));
      final features = spatial.volcano.features
          .map(
            (feature) => EruptionKrbFeature(
              volcanoName: feature.volcanoName,
              zone: feature.zone,
              mapYear: feature.mapYear,
              hazardDescription: feature.hazardDescription,
              sourceFeatureId: feature.sourceFeatureId,
              distanceToBoundaryMeters: feature.distanceToBoundaryMeters,
              exitBearingDegrees: feature.exitBearingDegrees,
            ),
          )
          .toList();
      final reports = <SiagaGuide>[];
      for (final name in features.map((f) => f.volcanoName).toSet()) {
        try {
          reports.add(await _loadSiagaGuide(name));
        } catch (_) {
          /* Unknown status remains unknown. */
        }
      }
      final assessment = assessEruptionLocation(
        spatialStatus: spatial.volcano.status,
        features: features,
        reports: reports,
        accuracyMeters: null,
        simulatedPoint: true,
      );
      if (!mounted || request != _simulationRequest) return;
      final guide = assessment.guide;
      setState(() {
        _simulationPoint = point;
        _simulationAnalyzing = false;
        _simulationAssessment = assessment;
        _simulationGuide = guide;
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

  @override
  void dispose() {
    if (_ownsHazardRepository) _hazardRepository.close();
    if (_ownsOsmRepository) _ownedOsmRepository?.close();
    if (_ownsRouteRepository) _routeRepository.close();
    super.dispose();
  }

  void _selectOsmFeature(OsmAssemblyPoint feature) {
    _routeRequestGeneration++;
    setState(() {
      _selectedOsmFeature = feature;
      _routeResult = null;
      _routeError = null;
      _routeLoading = false;
    });
  }

  // ignore: unused_element
  Future<void> _showOsmFeatureDetail(OsmAssemblyPoint feature) async {
    _selectOsmFeature(feature);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.ranah.surface,
      builder: (sheetContext) => _OsmFeatureQuickDetail(
        feature: feature,
        onShowRoute: feature.geometryType == 'Point'
            ? () {
                Navigator.of(sheetContext).pop();
                _calculateRoute(feature);
              }
            : null,
      ),
    );
  }

  Future<void> _calculateRoute(
    OsmAssemblyPoint feature, {
    bool consentAlreadyGranted = false,
  }) async {
    final origin = widget.currentLocation ?? _pendingLocationUpdate;
    if (origin == null || feature.geometryType != 'Point') return;
    if (!consentAlreadyGranted && !_routingConsentGranted) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => _RanahConsentDialog(
          title: const Text('Kirim koordinat untuk simulasi rute?'),
          content: const Text(
            'Koordinat lokasi perangkat dan tujuan akan diproses server RANAH '
            'dan diteruskan ke Valhalla demo untuk menghitung jalur. Data ini '
            'tidak menunjukkan jalan aman atau tujuan evakuasi resmi.',
          ),
          actions: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: dialogContext.ranah.textPrimary,
                backgroundColor: dialogContext.ranah.surfaceRaised,
                side: BorderSide(color: dialogContext.ranah.lineStrong),
                minimumSize: const Size(0, 48),
              ),
              key: const ValueKey('cancel-route-coordinate-sharing'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                foregroundColor: dialogContext.ranah.onAccent,
                backgroundColor: dialogContext.ranah.accent,
                minimumSize: const Size(0, 48),
              ),
              key: const ValueKey('confirm-route-coordinate-sharing'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Kirim dan hitung rute'),
            ),
          ],
        ),
      );
      if (accepted != true) return;
      _routingConsentGranted = true;
    }
    if (!mounted ||
        !(_sameCoordinates(origin, widget.currentLocation) ||
            _sameCoordinates(origin, _pendingLocationUpdate)) ||
        _selectedOsmFeature?.id != feature.id) {
      return;
    }

    final generation = ++_routeRequestGeneration;
    setState(() {
      _selectedOsmFeature = feature;
      _routeLoading = true;
      _routeError = null;
      _routeResult = null;
    });
    try {
      final result = await _routeRepository.calculate(
        latitude: origin.latitude,
        longitude: origin.longitude,
        destinationId: feature.id,
      );
      if (!_isCurrentRouteRequest(generation, origin, feature.id)) return;
      if (result.destinationId != feature.id) {
        throw const FormatException(
          'Respons routing mengembalikan tujuan berbeda.',
        );
      }
      setState(() {
        _routeResult = result;
        _routeLoading = false;
      });
    } catch (error) {
      if (!_isCurrentRouteRequest(generation, origin, feature.id)) return;
      setState(() {
        _routeError = _routeErrorText(error);
        _routeLoading = false;
        _routeResult = null;
      });
    }
  }

  bool _isCurrentRouteRequest(
    int generation,
    BrowserLocation origin,
    String destinationId,
  ) =>
      mounted &&
      generation == _routeRequestGeneration &&
      (_sameCoordinates(origin, widget.currentLocation) ||
          _sameCoordinates(origin, _pendingLocationUpdate)) &&
      _selectedOsmFeature?.id == destinationId;

  String _routeErrorText(Object error) => error is FormatException
      ? 'Respons routing tidak dapat divalidasi.'
      : 'Rute sementara tidak dapat dimuat. Tidak ada garis rute yang ditampilkan.';

  // ignore: unused_element
  void _closeRoute() {
    _routeRequestGeneration++;
    setState(() {
      _routeResult = null;
      _routeError = null;
      _routeLoading = false;
      _selectedOsmFeature = null;
    });
  }

  String _coordinateKey(BrowserLocation location) =>
      '${location.latitude.toStringAsFixed(5)},${location.longitude.toStringAsFixed(5)}';

  bool _isCurrentRequest(BrowserLocation location, int generation) =>
      mounted &&
      generation == _requestGeneration &&
      (_sameCoordinates(location, widget.currentLocation) ||
          _sameCoordinates(location, _pendingLocationUpdate));

  Future<OsmAssemblyPointDataset?> _loadOsmReferences() {
    if ((widget.currentLocation ?? _pendingLocationUpdate) == null ||
        _osmDataset != null) {
      return Future.value(_osmDataset);
    }
    final pending = _osmLoadFuture;
    if (pending != null) return pending;
    final future = _fetchOsmReferences();
    _osmLoadFuture = future;
    return future;
  }

  Future<OsmAssemblyPointDataset?> _fetchOsmReferences() async {
    setState(() {
      _osmLoading = true;
      // ignore: unused_field
      _osmError = null;
    });
    try {
      final dataset =
          await (widget.osmLoader?.call() ??
                  (widget.osmRepository ?? _ownedOsmRepository!).load())
              .timeout(const Duration(seconds: 18));
      if (!mounted) return null;
      setState(() {
        _osmDataset = dataset;
        _osmLoading = false;
      });
      return dataset;
    } catch (_) {
      if (!mounted) return null;
      setState(() {
        _osmError = 'Referensi peta pendukung belum dapat dimuat.';
        _osmLoading = false;
        _osmLoadFuture = null;
      });
      return null;
    }
  }

  Future<void> _analyzeHazards(
    BrowserLocation location,
    int generation, {
    bool force = false,
  }) async {
    final key = _coordinateKey(location);
    if (_analysisLoading || (!force && _hazardResolvedKey == key)) return;
    setState(() {
      _analysisLoading = true;
      _analysisError = null;
      _analysisResult = null;
    });
    try {
      final result = await _hazardRepository
          .analyze(latitude: location.latitude, longitude: location.longitude)
          .timeout(const Duration(seconds: 40));
      if (!_isCurrentRequest(location, generation)) return;
      setState(() {
        _analysisLoading = false;
        _analysisResult = result;
        _hazardResolvedKey = key;
      });
    } catch (error) {
      if (!_isCurrentRequest(location, generation)) return;
      setState(() {
        _analysisLoading = false;
        _analysisError = 'Analisis potensi bencana belum dapat dimuat.';
      });
    }
  }

  bool _sameCoordinates(BrowserLocation location, BrowserLocation? current) =>
      current != null &&
      current.latitude == location.latitude &&
      current.longitude == location.longitude;

  Future<BrowserAdministrativeArea?> _identifyArea(
    BrowserLocation location,
    int generation, {
    bool force = false,
  }) async {
    final key = _coordinateKey(location);
    if (_areaLoading || (!force && _areaResolvedKey == key)) {
      return widget.currentArea;
    }
    setState(() {
      _areaLoading = true;
      _areaError = null;
    });
    try {
      final area = await widget
          .areaLookup(location)
          .timeout(const Duration(seconds: 18));
      if (!mounted || !_isCurrentRequest(location, generation)) return null;
      if (RanahSimulationScope.maybeOf(context)?.isActive != true) {
        updateContactRegion(area?.regency, area?.province);
      }
      widget.onAreaChanged(area);
      setState(() {
        _areaLoading = false;
        _areaError = area == null ? 'Data alamat belum tersedia.' : null;
        _areaResolvedKey = key;
      });
      return area;
    } catch (_) {
      if (!_isCurrentRequest(location, generation)) return null;
      setState(() {
        _areaLoading = false;
        _areaError =
            'Wilayah belum dapat dimuat. Periksa koneksi lalu coba lagi.';
      });
      return null;
    }
  }

  Future<void> _findLocation() async {
    if (_simulationMode) _disableSimulationMode();
    if (_locationLoading) return;
    _routingConsentGranted = true;

    setState(() => _locationLoading = true);
    try {
      final location = await widget.locationReader().timeout(
        const Duration(seconds: 22),
      );
      if (!location.isValid) {
        throw const BrowserLocationException(
          BrowserLocationFailure.unavailable,
        );
      }
      if (!mounted) return;
      final generation = ++_requestGeneration;
      final sameLocation = _sameCoordinates(location, widget.currentLocation);
      setState(() {
        _areaLoading = false;
        _analysisLoading = false;
        _areaError = null;
        _analysisError = null;
      });
      if (!sameLocation) {
        _areaResolvedKey = null;
        _hazardResolvedKey = null;
        setState(() {
          _analysisResult = null;
        });
        widget.onAreaChanged(null);
      }
      _pendingLocationUpdate = location;
      widget.onLocationChanged(location);
      setState(() => _locationLoading = false);
      _routeRequestGeneration++;
      _routeResult = null;
      _routeError = null;
      _routeLoading = false;
      _selectedOsmFeature = null;
      if (RanahSimulationScope.maybeOf(context)?.isActive != true) {
        updateContactRegion(null, null);
      }
      unawaited(_identifyArea(location, generation));
      setState(() {
        _mapGuide = null;
        _mapAssessment = null;
        _mapGuideError = null;
        _mapGuideLoading = true;
      });
      try {
        final spatial = await _hazardRepository
            .analyze(latitude: location.latitude, longitude: location.longitude)
            .timeout(const Duration(seconds: 40));
        final features = spatial.volcano.features
            .map(
              (feature) => EruptionKrbFeature(
                volcanoName: feature.volcanoName,
                zone: feature.zone,
                mapYear: feature.mapYear,
                hazardDescription: feature.hazardDescription,
                sourceFeatureId: feature.sourceFeatureId,
                distanceToBoundaryMeters: feature.distanceToBoundaryMeters,
                exitBearingDegrees: feature.exitBearingDegrees,
              ),
            )
            .toList();
        final reports = <SiagaGuide>[];
        for (final name in features.map((f) => f.volcanoName).toSet()) {
          try {
            reports.add(await _loadSiagaGuide(name));
          } catch (_) {
            /* Unknown status remains unknown. */
          }
        }
        final assessment = assessEruptionLocation(
          spatialStatus: spatial.volcano.status,
          features: features,
          reports: reports,
          accuracyMeters: location.accuracyMeters,
        );
        if (mounted && generation == _requestGeneration) {
          setState(() {
            _mapAssessment = assessment;
            _mapGuide = assessment.guide;
          });
        }
      } catch (_) {
        if (mounted && generation == _requestGeneration) {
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
        if (mounted && generation == _requestGeneration) {
          setState(() => _mapGuideLoading = false);
        }
      }
      if ((location.accuracyMeters ?? 0) > 1000) {
        _showMessage(
          'Lokasi ditemukan, tetapi akurasinya rendah '
          '(±${location.accuracyMeters!.round()} m).',
        );
      }
    } on BrowserLocationException catch (error) {
      if (!mounted) return;
      setState(() => _locationLoading = false);
      _showMessage(_locationError(error.failure));
    } on TimeoutException {
      if (!mounted) return;
      setState(() => _locationLoading = false);
      _showMessage(_locationError(BrowserLocationFailure.timeout));
    } catch (_) {
      if (!mounted) return;
      setState(() => _locationLoading = false);
      _showMessage(
        'Lokasi tidak dapat diperoleh. Pastikan browser mendukung lokasi dan situs dibuka melalui HTTPS atau localhost.',
      );
    }
  }

  void _retryArea() {
    final location = widget.currentLocation;
    if (location != null) {
      unawaited(_identifyArea(location, _requestGeneration, force: true));
    }
  }

  void _retryHazards() {
    final location = widget.currentLocation;
    if (location != null) {
      unawaited(_analyzeHazards(location, _requestGeneration, force: true));
    }
  }

  // ignore: unused_element
  void _retryOsm() => unawaited(_loadOsmReferences());

  // ignore: unused_element
  Future<void> _calculateAutomaticNearbyRoute(
    BrowserLocation location,
    int generation,
    Future<OsmAssemblyPointDataset?> osmFuture,
    Future<BrowserAdministrativeArea?> areaFuture,
  ) async {
    final results = await Future.wait<Object?>([osmFuture, areaFuture]);
    if (!_isCurrentRequest(location, generation)) return;
    final dataset = results[0] as OsmAssemblyPointDataset?;
    final area = results[1] as BrowserAdministrativeArea?;
    if (!_isPadangCity(area?.regency)) {
      _showMessage(
        'Wilayah Kota Padang belum terkonfirmasi; simulasi jalur tidak dijalankan.',
      );
      return;
    }
    if (dataset == null) {
      _showMessage(
        'Belum tersedia titik kumpul yang dapat dirutekan di sekitar lokasi Anda.',
      );
      return;
    }

    final origin = LatLng(location.latitude, location.longitude);
    final candidates =
        dataset.features
            .where(
              (feature) =>
                  feature.geometryType == 'Point' &&
                  feature.point != null &&
                  feature.point!.latitude >= -90 &&
                  feature.point!.latitude <= 90 &&
                  feature.point!.longitude >= -180 &&
                  feature.point!.longitude <= 180,
            )
            .map(
              (feature) => (
                feature: feature,
                distanceKm: const Distance().as(
                  LengthUnit.Kilometer,
                  origin,
                  feature.point!,
                ),
              ),
            )
            .where(
              (candidate) =>
                  candidate.distanceKm <= _maximumAutomaticRouteDistanceKm,
            )
            .toList()
          ..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));

    if (candidates.isEmpty) {
      _showMessage(
        'Belum tersedia titik kumpul yang dapat dirutekan di sekitar lokasi Anda.',
      );
      return;
    }

    final destination = candidates.first.feature;
    if (!_isCurrentRequest(location, generation)) return;
    _selectOsmFeature(destination);
    await _calculateRoute(destination, consentAlreadyGranted: true);
  }

  bool _isPadangCity(String? regency) {
    final normalized = regency
        ?.toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return normalized == 'padang' || normalized == 'kota padang';
  }

  String _locationError(BrowserLocationFailure failure) => switch (failure) {
    BrowserLocationFailure.permissionDenied => 'Izin lokasi ditolak. Izinkan lokasi pada pengaturan browser lalu coba lagi.',
    BrowserLocationFailure.timeout =>
      'Browser tidak memperoleh lokasi sebelum batas waktu. Coba lagi.',
    BrowserLocationFailure.unsupported => 'Browser tidak mendukung geolokasi atau situs perlu dibuka melalui HTTPS/localhost.',
    BrowserLocationFailure.unavailable =>
      'Lokasi perangkat tidak tersedia. Periksa layanan lokasi lalu coba lagi.',
  };

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final mobile = width < 700;
      final contentWidth = width > RanahLayout.maxContentWidth
          ? RanahLayout.maxContentWidth
          : width;
      final horizontalInset = mobile ? 8.0 : 20.0;
      final viewportHeight = MediaQuery.sizeOf(context).height;
      final mapHeight = RanahMapLayout.heightFor(
        screenWidth: width,
        screenHeight: viewportHeight,
      );
      final location = widget.currentLocation;

      return RanahPageScrollLayout(
        maxContentWidth: contentWidth,
        horizontalInset: horizontalInset,
        title: _MapTitleBanner(maxContentWidth: contentWidth),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: mobile ? RanahSpacing.sm : RanahSpacing.lg),
            if (location != null) ...[
              Padding(
                padding: EdgeInsets.only(bottom: RanahSpacing.lg),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: RanahBackButton(
                    label: 'Kembali ke peta',
                    onPressed: () {
                      widget.onLocationChanged(null);
                      widget.onAreaChanged(null);
                    },
                  ),
                ),
              ),
            ],
            RanahFullBleed(
              height: mapHeight,
              child: _InteractiveMap(
                key: ValueKey(
                  _simulationMode
                      ? 'simulation-map'
                      : location == null
                      ? 'indonesia-map'
                      : 'user-map-${location.latitude},${location.longitude}',
                ),
                location: location,
                tilesEnabled: widget.tilesEnabled,
                statuses: {
                  for (final r
                      in (widget.gunung.isNotEmpty
                          ? widget.gunung
                          : _overviewRecords))
                    normalizeVolcanoName(r.nama): r.statusAktivitas,
                },
                osmFeatures: const [],
                selectedFeatureId: null,
                route: null,
                onFeatureTap: (_) {},
                onVolcanoTap: _openOverviewReport,
                simulationPoint: _simulationPoint,
                onTap:
                    _simulationMode &&
                        !_simulationAnalyzing &&
                        _simulationAssessment == null
                    ? (_, point) {
                        final selection = BrowserLocation(
                          latitude: point.latitude,
                          longitude: point.longitude,
                        );
                        setState(() {
                          _simulationPoint = selection;
                          _simulationAssessment = null;
                          _simulationGuide = null;
                          _simulationError = null;
                        });
                      }
                    : null,
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: EruptionLevelLegend(),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                'Data peta: © OpenStreetMap contributors · ODbL. Ikon gunung menampilkan lokasi laporan.',
                style: TextStyle(
                  fontSize: 10,
                  color: context.ranah.textSecondary,
                ),
              ),
            ),
            if (_simulationMode) ...[
              const SizedBox(height: RanahSpacing.md),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalInset),
                child: _buildSimulationPanel(),
              ),
            ],
            _buildMapActions(mobile),
            if (location != null &&
                (!_simulationMode ||
                    RanahSimulationScope.maybeOf(context)?.isActive == true))
              _buildLocationDetails(mobile, location),
          ],
        ),
      );
    },
  );

  Widget _buildMapActions(bool mobile) => Padding(
    padding: EdgeInsets.fromLTRB(
      mobile ? RanahSpacing.sm : 0,
      RanahSpacing.lg,
      mobile ? RanahSpacing.sm : 0,
      0,
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final gap = mobile ? RanahSpacing.md : RanahSpacing.xl;
        final actionWidth = mobile
            ? constraints.maxWidth
            : (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: RanahSpacing.lg,
          children: [
            SizedBox(
              width: constraints.maxWidth,
              child: Text(
                'Tekan tombol untuk melihat gunung terdekat, status, dan rekomendasi erupsi sesuai lokasi.',
                style: TextStyle(
                  fontSize: 12,
                  color: context.ranah.textSecondary,
                  height: 1.4,
                ),
              ),
            ),
            _MapAction(
              width: actionWidth,
              buttonKey: const ValueKey('find-device-location'),
              icon: Icons.location_on_rounded,
              label: _locationLoading
                  ? 'Mencari Lokasi...'
                  : 'Temukan Lokasi Saya',
              description: 'Lihat gunung terdekat dan rekomendasi erupsi.',
              onTap: _locationLoading ? null : _findLocation,
              loading: _locationLoading,
            ),
            _MapAction(
              width: actionWidth,
              icon: Icons.landscape_rounded,
              label: 'Laporan Aktivitas Gunung',
              description: 'Buka data aktivitas gunung dari RANAH.',
              onTap: widget.onActivityTap,
            ),
            _MapAction(
              width: actionWidth,
              buttonKey: const ValueKey('simulate-point'),
              icon: Icons.touch_app_rounded,
              label: _simulationMode ? 'Batal' : 'Atur Lokasi Manual',
              description: 'Uji paparan KRB dengan titik pilihan, bukan lokasi perangkat.',
              onTap: _simulationMode
                  ? _disableSimulationMode
                  : _enableSimulationMode,
            ),
            _MapAction(
              width: actionWidth,
              icon: Icons.school_outlined,
              label: 'Mode Simulasi',
              description: 'Ubah posisi dan status Marapi untuk sesi ini.',
              onTap: () {
                final simulation = RanahSimulationScope.maybeOf(context);
                if (simulation?.isActive != true && _simulationMode) {
                  _disableSimulationMode();
                }
                simulation?.toggle();
              },
            ),
          ],
        );
      },
    ),
  );

  Widget _buildSimulationPanel() {
    final tokens = context.ranah;
    final point = _simulationPoint;
    final assessment = _simulationAssessment;
    return Container(
      padding: const EdgeInsets.all(RanahSpacing.md),
      decoration: BoxDecoration(
        color: tokens.surfaceRaised,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        border: Border.all(color: tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Lokasi manual',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            point == null
                ? 'Ketuk peta untuk memilih titik. Analisis hanya memakai titik ini, bukan lokasi perangkat.'
                : 'Titik ${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}',
            style: TextStyle(fontSize: 12, color: tokens.textSecondary),
          ),
          if (assessment == null && !_simulationAnalyzing)
            ManualCoordinateButton(
              onSelected: (lat, lon) => setState(() {
                _simulationPoint = BrowserLocation(
                  latitude: lat,
                  longitude: lon,
                );
                _simulationError = null;
              }),
            ),
          if (point != null && assessment == null)
            const Text(
              'Dengan memilih Gunakan titik ini, koordinat dikirim ke layanan RANAH dan BIG untuk memeriksa peta.',
            ),
          if (point != null && assessment == null) ...[
            const SizedBox(height: RanahSpacing.md),
            FilledButton.icon(
              key: const ValueKey('analyze-simulation-point'),
              onPressed: _simulationAnalyzing
                  ? null
                  : () => _analyzeSimulationPoint(point),
              icon: _simulationAnalyzing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.analytics_outlined, size: 18),
              label: Text(
                _simulationAnalyzing ? 'Menganalisis…' : 'Gunakan titik ini',
              ),
            ),
          ],
          if (_simulationError case final message?) ...[
            const SizedBox(height: RanahSpacing.sm),
            Text(
              message,
              style: TextStyle(fontSize: 12, color: tokens.warningText),
            ),
          ],
          if (assessment != null) ...[
            const SizedBox(height: RanahSpacing.md),
            SiagaMapCard(
              volcanoName: _simulationGuide?.name ?? 'Lokasi manual',
              guide: _simulationGuide,
              assessment: assessment,
              onOpenGuide: _openSimulationGuide,
            ),
            const SizedBox(height: RanahSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('change-simulation-point'),
                    onPressed: () => setState(() {
                      _simulationPoint = null;
                      _simulationAssessment = null;
                      _simulationGuide = null;
                      _simulationError = null;
                    }),
                    child: const Text('Ganti titik'),
                  ),
                ),
                const SizedBox(width: RanahSpacing.sm),
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('end-simulation'),
                    onPressed: _disableSimulationMode,
                    child: const Text('Hapus titik'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLocationDetails(bool mobile, BrowserLocation location) {
    final simulation = RanahSimulationScope.maybeOf(context);
    final active = simulation?.isActive == true;
    final nearest = SiagaLocation(
      location.latitude,
      location.longitude,
      location.accuracyMeters,
    ).nearest;
    final area = active
        ? const BrowserAdministrativeArea(
            province: RanahSimulationController.province,
            regency: 'Kabupaten Agam',
            locality: 'Batu Palano',
            source: 'Mode simulasi',
          )
        : widget.currentArea;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        mobile ? RanahSpacing.xs : 0,
        RanahSpacing.md,
        mobile ? RanahSpacing.xs : 0,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CurrentLocationCard(
            location: location,
            area: area,
            loading: active ? false : _areaLoading,
            error: active ? null : _areaError,
            onRetryArea: _retryArea,
            locationLoading: _locationLoading,
            onRefreshLocation: _findLocation,
          ),
          const SizedBox(height: RanahSpacing.md),
          SiagaMapCard(
            volcanoName: active ? 'Marapi' : nearest.name,
            guide: active ? null : _mapGuide,
            assessment: active
                ? simulation!.simulatedAssessment
                : _mapAssessment,
            loading: active ? false : _mapGuideLoading,
            error: active ? null : _mapGuideError,
            onOpenGuide: active || _mapAssessment != null
                ? _openSiagaPreview
                : null,
          ),
          const SizedBox(height: RanahSpacing.md),
          _NearbyVolcanoList(
            area: area,
            areaLoading: active ? false : _areaLoading,
            areaError: active ? null : _areaError,
            location: location,
            records: widget.gunung,
            isLoading: widget.gunungLoading,
            error: active ? null : widget.gunungError,
            onRetry: widget.onRetryGunung,
            onOpenReport: widget.onOpenReport,
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _legacyLocationDetails(bool mobile, BrowserLocation location) =>
      Padding(
        padding: EdgeInsets.fromLTRB(
          mobile ? RanahSpacing.xs : 0,
          RanahSpacing.md,
          mobile ? RanahSpacing.xs : 0,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CurrentLocationCard(
              location: location,
              area: widget.currentArea,
              loading: _areaLoading,
              error: _areaError,
              onRetryArea: _retryArea,
              locationLoading: _locationLoading,
              onRefreshLocation: _findLocation,
            ),
            const SizedBox(height: RanahSpacing.lg),
            const _SectionHeading(
              icon: Icons.alt_route_rounded,
              title: 'Simulasi Rute',
              subtitle: 'Bukan jalur evakuasi resmi',
            ),
            const SizedBox(height: RanahSpacing.sm),
            _UnavailableCard(
              icon: Icons.alt_route_rounded,
              title: 'Referensi OSM ditampilkan pada peta.',
              description: 'Fitur yang terlihat belum diverifikasi sebagai fasilitas evakuasi, tidak menyatakan titik aman untuk tsunami, dan tidak berarti sebagai tujuan terdekat.',
              action: widget.onOpenEvacuation == null
                  ? null
                  : TextButton.icon(
                      key: const ValueKey('open-osm-evacuation-references'),
                      onPressed: widget.onOpenEvacuation,
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Detail sumber OSM'),
                      style: TextButton.styleFrom(
                        foregroundColor: context.ranah.accent,
                      ),
                    ),
            ),
            const SizedBox(height: RanahSpacing.lg),
            _SectionHeading(
              icon: Icons.landscape_outlined,
              title: 'Gunung Aktif Sekitar',
              subtitle: widget.currentArea?.province == null
                  ? 'Data ditampilkan setelah wilayah ditemukan'
                  : 'Provinsi ${widget.currentArea!.province}',
              trailing: TextButton(
                onPressed: widget.onActivityTap,
                child: const Text('Lihat daftar'),
              ),
            ),
            const SizedBox(height: RanahSpacing.sm),
            _NearbyVolcanoList(
              area: widget.currentArea,
              areaLoading: _areaLoading,
              areaError: _areaError,
              location: location,
              records: widget.gunung,
              isLoading: widget.gunungLoading,
              error: widget.gunungError,
              onRetry: widget.onRetryGunung,
              onOpenReport: widget.onOpenReport,
            ),
            const SizedBox(height: RanahSpacing.lg),
            const _SectionHeading(
              icon: Icons.monitor_heart_outlined,
              title: 'Potensi Bencana di Lokasi',
              subtitle: 'Analisis data geospasial tersedia atas permintaan',
            ),
            const SizedBox(height: RanahSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Analisis empat kategori dijalankan otomatis setelah lokasi diperoleh. Ini adalah kajian data bahaya wilayah, bukan peringatan kejadian real-time atau pernyataan aman.',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.ranah.textSecondary,
                    height: 1.35,
                  ),
                ),
                if (_analysisError != null) ...[
                  const SizedBox(height: 8),
                  _UnavailableCard(
                    icon: Icons.cloud_off,
                    title: 'Analisis belum dapat dimuat.',
                    description: _analysisError!,
                    action: TextButton.icon(
                      key: const ValueKey('retry-hazard-analysis'),
                      onPressed: _analysisLoading ? null : _retryHazards,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba lagi'),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: RanahSpacing.sm),
            LayoutBuilder(
              builder: (context, box) {
                final columns = mobile ? 1 : 2;
                final gap = RanahSpacing.sm;
                final cardWidth =
                    (box.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final hazard in _hazardTypes)
                      SizedBox(
                        width: cardWidth,
                        child: _analysisResult == null
                            ? _UnavailableCard(
                                icon: hazard.$1,
                                title: _analysisLoading
                                    ? 'Menganalisis ${hazard.$2}...'
                                    : hazard.$2,
                                description: _analysisLoading
                                    ? 'Menunggu hasil untuk koordinat lokasi yang dipilih.'
                                    : _analysisError != null
                                    ? 'Layanan analisis tidak tersedia.'
                                    : hazard.$2 == 'Letusan Gunung Api'
                                    ? 'Informasi kawasan rawan gunung api belum dapat ditentukan untuk lokasi ini.'
                                    : 'Belum dianalisis pada tahap ini.',
                              )
                            : switch (hazard.$2) {
                                'Tsunami' => _RasterHazardCard(
                                  icon: hazard.$1,
                                  label: hazard.$2,
                                  result: _analysisResult!.tsunami,
                                  analyzedAt: _analysisResult!.analyzedAt,
                                  locationUncertain:
                                      location.accuracyMeters == null ||
                                      location.accuracyMeters! > 1000,
                                ),
                                'Banjir' => _RasterHazardCard(
                                  icon: hazard.$1,
                                  label: hazard.$2,
                                  result: _analysisResult!.flood,
                                  analyzedAt: _analysisResult!.analyzedAt,
                                  locationUncertain:
                                      location.accuracyMeters == null ||
                                      location.accuracyMeters! > 1000,
                                ),
                                'Gempa Bumi' => _RasterHazardCard(
                                  icon: hazard.$1,
                                  label: hazard.$2,
                                  result: _analysisResult!.earthquake,
                                  analyzedAt: _analysisResult!.analyzedAt,
                                  locationUncertain:
                                      location.accuracyMeters == null ||
                                      location.accuracyMeters! > 1000,
                                ),
                                'Letusan Gunung Api' => _VolcanoHazardCard(
                                  result: _analysisResult!,
                                  locationUncertain:
                                      location.accuracyMeters == null ||
                                      location.accuracyMeters! > 1000,
                                ),
                                _ => const SizedBox.shrink(),
                              },
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      );
}

const _hazardTypes = <(IconData, String)>[
  (Icons.waves_rounded, 'Tsunami'),
  (Icons.water_rounded, 'Banjir'),
  (Icons.vibration_rounded, 'Gempa Bumi'),
  (Icons.landscape_rounded, 'Letusan Gunung Api'),
];

class _InteractiveMap extends StatelessWidget {
  const _InteractiveMap({
    required this.location,
    required this.tilesEnabled,
    required this.statuses,
    required this.osmFeatures,
    required this.selectedFeatureId,
    required this.route,
    required this.onFeatureTap,
    required this.onVolcanoTap,
    this.simulationPoint,
    this.onTap,
    super.key,
  });

  final BrowserLocation? location;
  final bool tilesEnabled;
  final Map<String, String?> statuses;
  final List<OsmAssemblyPoint> osmFeatures;
  final String? selectedFeatureId;
  final RouteSimulationResult? route;
  final ValueChanged<OsmAssemblyPoint> onFeatureTap;
  final ValueChanged<VolcanoReference> onVolcanoTap;
  final BrowserLocation? simulationPoint;
  final void Function(TapPosition, LatLng)? onTap;

  @override
  Widget build(BuildContext context) {
    final session = RanahSimulationScope.maybeOf(context);
    final active = session?.isActive == true;
    final deviceCenter = location == null
        ? null
        : LatLng(location!.latitude, location!.longitude);
    final point = simulationPoint;
    // Without a device fix, simulation starts framed on the Sumbar volcanoes
    // so the first tap lands at a usable scale.
    final center = point != null
        ? LatLng(point.latitude, point.longitude)
        : deviceCenter ??
              (onTap != null
                  ? const LatLng(-0.38, 100.47)
                  : const LatLng(-2.5, 118));
    final hasFocus = point != null || deviceCenter != null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(RanahRadii.xs),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FlutterMap(
            key: ValueKey(active),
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
                  ? 13
                  : (onTap != null ? 10 : 4.2),
              minZoom: 2,
              maxZoom: 18,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all,
              ),
              onTap:
                  onTap ??
                  (active ? (_, point) => session!.select(point) : null),
            ),
            children: [
              if (tilesEnabled)
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.ranah.web',
                  maxNativeZoom: 19,
                ),
              PolygonLayer(
                polygons: [
                  for (final feature in osmFeatures)
                    if (feature.geometryType == 'Polygon')
                      Polygon(
                        points: feature.rings.first,
                        holePointsList: feature.rings.skip(1).toList(),
                        color: const Color(0x5541C6D7),
                        borderColor: RanahColors.accent,
                        borderStrokeWidth: 2,
                      ),
                ],
              ),
              if (route case final currentRoute?)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: currentRoute.coordinates,
                      color: const Color(0xFFFFD166),
                      strokeWidth: 5,
                      borderColor: RanahColors.backgroundStart,
                      borderStrokeWidth: 1.5,
                    ),
                  ],
                ),
              Builder(
                builder: (context) {
                  final size =
                      (46 * (1 + (MapCamera.of(context).zoom - 4) * .1)).clamp(
                        46.0,
                        96.0,
                      );
                  return MarkerLayer(
                    markers: [
                      // Markers show reported activity level; no KRB overlay.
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
                                    Shadow(color: Colors.white, blurRadius: 3),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      for (final feature in osmFeatures)
                        Marker(
                          point: feature.displayPosition,
                          width: 54,
                          height: 58,
                          child: Semantics(
                            button: true,
                            label:
                                '${feature.name ?? 'Objek OSM'}, ${feature.geometryType}, belum diverifikasi',
                            child: GestureDetector(
                              onTap: () => onFeatureTap(feature),
                              child: Icon(
                                feature.geometryType == 'Point'
                                    ? Icons.location_on
                                    : Icons.crop_square_rounded,
                                key: ValueKey('map-osm-feature-${feature.id}'),
                                color: feature.id == selectedFeatureId
                                    ? const Color(0xFFFFD166)
                                    : const Color(0xFF62D2E0),
                                size: 40,
                                shadows: const [
                                  Shadow(
                                    color: Colors.black54,
                                    blurRadius: 4,
                                    offset: Offset(0, 2),
                                  ),
                                ],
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
                          child: IgnorePointer(
                            child: Semantics(
                              label: 'Lokasi perangkat saat ini',
                              child: const Icon(
                                Icons.location_pin,
                                key: ValueKey('device-location-marker'),
                                color: Color(0xFFFF3941),
                                size: 44,
                                shadows: [
                                  Shadow(
                                    color: Colors.black54,
                                    blurRadius: 4,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                            ),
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
                          child: IgnorePointer(
                            child: Semantics(
                              label: 'Lokasi manual',
                              child: const Icon(
                                Icons.touch_app_rounded,
                                key: ValueKey('simulation-point-marker'),
                                color: Color(0xFFFFB020),
                                size: 40,
                                shadows: [
                                  Shadow(
                                    color: Colors.black54,
                                    blurRadius: 4,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (active) SimulationRoadLayer(controller: session!),
              if (tilesEnabled)
                const RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution('© OpenStreetMap contributors'),
                  ],
                ),
            ],
          ),
          Positioned(
            top: 8,
            right: 9,
            child: _MapTag(
              text: location == null ? 'Peta interaktif' : 'Lokasi Anda',
            ),
          ),
          if (!tilesEnabled)
            const IgnorePointer(
              child: Center(
                child: Text(
                  'Latar peta membutuhkan koneksi internet',
                  style: TextStyle(
                    color: Colors.white,
                    shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OsmFeatureQuickDetail extends StatelessWidget {
  const _OsmFeatureQuickDetail({required this.feature, this.onShowRoute});

  final OsmAssemblyPoint feature;
  final VoidCallback? onShowRoute;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              feature.name ?? 'Objek OpenStreetMap',
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'Geometri: ${feature.geometryType}',
              style: TextStyle(color: tokens.textSecondary),
            ),
            Text(
              'Sumber: OpenStreetMap · ${feature.id}',
              style: TextStyle(color: tokens.textSecondary),
            ),
            Text(feature.status, style: TextStyle(color: tokens.warningText)),
            const SizedBox(height: 6),
            Text(
              'Data ini belum diverifikasi sebagai fasilitas evakuasi dan tidak menetapkan keamanan tsunami.',
              style: TextStyle(color: tokens.textPrimary),
            ),
            if (feature.geometryType == 'Polygon')
              Text(
                'Area ditampilkan apa adanya; penanda pilihannya bukan akses masuk.',
                style: TextStyle(color: tokens.textSecondary),
              ),
            if (feature.geometryType == 'Polygon')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Rute tidak tersedia: dataset belum menyediakan titik akses yang valid untuk area ini.',
                  style: TextStyle(color: tokens.warningText),
                ),
              ),
            if (onShowRoute != null) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: ValueKey('show-route-${feature.id}'),
                  onPressed: onShowRoute,
                  icon: const Icon(Icons.alt_route_rounded),
                  label: const Text('Tampilkan Jalur'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ignore: unused_element
class _RouteSimulationPanel extends StatelessWidget {
  const _RouteSimulationPanel({
    required this.selectedFeature,
    required this.features,
    required this.loading,
    required this.error,
    required this.route,
    required this.onSelectFeature,
    required this.onShowRoute,
    required this.onClose,
  });

  final OsmAssemblyPoint? selectedFeature;
  final List<OsmAssemblyPoint> features;
  final bool loading;
  final String? error;
  final RouteSimulationResult? route;
  final ValueChanged<OsmAssemblyPoint> onSelectFeature;
  final VoidCallback? onShowRoute;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final selected = selectedFeature;
    return Container(
      key: const ValueKey('route-simulation-panel'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        border: Border.all(color: tokens.line),
        boxShadow: tokens.elevation,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.alt_route_rounded, color: tokens.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Simulasi rute pejalan kaki',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Jika Anda menyetujui lokasi dan simulasi jalur, satu titik Point OSM terdekat dalam cakupan Padang dapat diminta otomatis melalui Laravel. Anda juga dapat memilih Point lain. Polygon tidak digunakan sebagai pintu masuk.',
            style: TextStyle(color: tokens.textSecondary, fontSize: 12),
          ),
          if (features.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 7,
              runSpacing: 4,
              children: [
                for (final feature in features)
                  OutlinedButton.icon(
                    key: ValueKey('select-route-destination-${feature.id}'),
                    onPressed: loading ? null : () => onSelectFeature(feature),
                    icon: Icon(
                      feature.geometryType == 'Point'
                          ? Icons.location_on_outlined
                          : Icons.crop_square_rounded,
                      size: 17,
                    ),
                    label: Text(
                      feature.geometryType == 'Point'
                          ? 'Pilih tujuan: ${feature.name ?? feature.id}'
                          : 'Pilih area: ${feature.name ?? feature.id}',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: RanahColors.line),
                    ),
                  ),
              ],
            ),
          ],
          if (selected != null) ...[
            const SizedBox(height: 8),
            Text(
              'Tujuan: ${selected.name ?? 'Objek OSM tanpa nama'}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              selected.status,
              style: const TextStyle(color: Color(0xFFFFD37A), fontSize: 12),
            ),
            if (selected.geometryType == 'Polygon')
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  'Tidak ada garis rute: area Polygon tidak digunakan sebagai pintu masuk.',
                  style: TextStyle(color: tokens.warningText, fontSize: 12),
                ),
              ),
          ],
          if (loading) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
            const SizedBox(height: 5),
            Text(
              'Mencari rute jalan kaki…',
              style: TextStyle(color: tokens.textSecondary, fontSize: 12),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(
              error!,
              key: const ValueKey('route-error'),
              style: TextStyle(color: tokens.warningText, fontSize: 12),
            ),
          ],
          if (route case final currentRoute?) ...[
            const SizedBox(height: 8),
            if (currentRoute.durationSeconds != null)
              Text(
                'Perkiraan durasi berjalan kaki: ${_formatRouteDuration(currentRoute.durationSeconds!)}',
                key: const ValueKey('route-estimated-duration'),
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            Text(
              'Jarak jaringan jalan: ${currentRoute.distanceKm.toStringAsFixed(2)} km',
              key: const ValueKey('route-distance'),
              style: TextStyle(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              currentRoute.warning,
              key: const ValueKey('route-warning'),
              style: TextStyle(
                color: tokens.warningText,
                fontSize: 12,
                height: 1.35,
              ),
            ),
            Text(
              '${currentRoute.method} · ${currentRoute.attribution}',
              style: TextStyle(color: tokens.textMuted, fontSize: 11),
            ),
          ],
          if (selected != null && selected.geometryType == 'Point') ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                  key: const ValueKey('calculate-selected-route'),
                  onPressed: loading ? null : onShowRoute,
                  icon: const Icon(Icons.alt_route_rounded),
                  label: Text(
                    loading ? 'Menghitung...' : 'Tampilkan simulasi rute',
                  ),
                ),
                if (route != null || error != null)
                  TextButton.icon(
                    key: const ValueKey('close-simulated-route'),
                    onPressed: loading ? null : onClose,
                    icon: const Icon(Icons.close),
                    label: const Text('Tutup rute'),
                    style: TextButton.styleFrom(
                      foregroundColor: tokens.textPrimary,
                    ),
                  ),
              ],
            ),
          ],
          if (selected == null)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text(
                'Belum ada tujuan dipilih. Rute tidak diminta otomatis.',
                style: TextStyle(color: tokens.textSecondary, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

String _formatRouteDuration(double seconds) {
  final minutes = (seconds / 60).ceil();
  if (minutes < 60) return '$minutes menit';
  final hours = minutes ~/ 60;
  final remainingMinutes = minutes % 60;
  return remainingMinutes == 0
      ? '$hours jam'
      : '$hours jam $remainingMinutes menit';
}

class _MapTitleBanner extends StatelessWidget {
  const _MapTitleBanner({required this.maxContentWidth});

  final double maxContentWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahFullWidthTitleBackground(
      color: tokens.surfaceRaised,
      maxContentWidth: maxContentWidth,
      bottomBorder: BorderSide(color: tokens.line),
      showContours: false,
      child: RanahFeatureHeader(
        icon: Icons.landscape_outlined,
        eyebrow: 'Peta dan kesiapsiagaan',
        title: 'Peta dan Siaga Erupsi',
        subtitle: 'Gunung api dan panduan sesuai lokasi',
        eyebrowStyle: RanahPageHeaderStyle.kickerFor(context),
        titleStyle: RanahPageHeaderStyle.titleFor(context),
        subtitleStyle: RanahPageHeaderStyle.subtitleFor(context),
        background: tokens.surfaceRaised,
        borderRadius: BorderRadius.zero,
        border: Border(bottom: BorderSide(color: tokens.line)),
        minHeight: RanahPageHeaderStyle.minHeight,
        padding: const EdgeInsets.symmetric(
          horizontal: RanahPageHeaderStyle.horizontalPadding,
          vertical: RanahPageHeaderStyle.verticalPadding,
        ),
        iconSize: RanahPageHeaderStyle.iconSize + 14,
        iconGap: RanahPageHeaderStyle.iconGap,
      ),
    );
  }
}

class _MapAction extends StatelessWidget {
  const _MapAction({
    required this.width,
    required this.icon,
    required this.label,
    required this.description,
    required this.onTap,
    this.loading = false,
    this.buttonKey,
  });

  final double width;
  final IconData icon;
  final String label;
  final String description;
  final VoidCallback? onTap;
  final bool loading;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final isPrimary = buttonKey != null;
    return SizedBox(
      width: width,
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: buttonKey,
              onPressed: onTap,
              icon: loading
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: isPrimary ? tokens.onAccent : tokens.textPrimary,
                      ),
                    )
                  : Icon(icon, size: 17),
              label: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: isPrimary ? tokens.accent : tokens.surface,
                minimumSize: const Size(48, 52),
                side: isPrimary
                    ? BorderSide.none
                    : BorderSide(color: tokens.line),
                foregroundColor: isPrimary
                    ? tokens.onAccent
                    : tokens.textPrimary,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(RanahRadii.md),
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(color: tokens.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _CurrentLocationCard extends StatelessWidget {
  const _CurrentLocationCard({
    required this.location,
    required this.area,
    required this.loading,
    required this.error,
    required this.onRetryArea,
    required this.locationLoading,
    required this.onRefreshLocation,
  });

  final BrowserLocation location;
  final BrowserAdministrativeArea? area;
  final bool loading;
  final String? error;
  final VoidCallback onRetryArea;
  final bool locationLoading;
  final VoidCallback onRefreshLocation;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final simulation = RanahSimulationScope.maybeOf(context);
    final active = simulation?.isActive == true;
    final accuracy = location.accuracyMeters;
    final lowAccuracy = accuracy != null && accuracy > 1000;
    final street = _usableAddress(area?.street);
    final locality = _usableAddress(area?.locality);
    final regency = _usableAddress(area?.regency);
    final province = _usableAddress(area?.province);
    final primaryCandidates = [
      street,
      locality,
      regency,
      province,
    ].whereType<String>().toList(growable: false);
    final primary = active
        ? simulation!.simulatedAddress
        : primaryCandidates.isEmpty
        ? null
        : primaryCandidates.first;
    final candidates = <(String, String?)>[
      ('Wilayah setempat', locality),
      ('Kecamatan', _usableAddress(area?.district)),
      ('Kota/Kabupaten', regency),
      ('Provinsi', province),
    ];
    final seen = <String>{if (primary != null) primary.toLowerCase()};
    final addressDetails = <(String, String)>[];
    for (final candidate in candidates) {
      final value = candidate.$2;
      if (value != null && seen.add(value.toLowerCase())) {
        addressDetails.add((candidate.$1, value));
      }
    }
    return Container(
      key: const ValueKey('current-device-location'),
      padding: const EdgeInsets.all(RanahSpacing.lg),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        border: Border.all(color: tokens.line),
        boxShadow: tokens.elevation,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.location_pin, color: tokens.eruption, size: 25),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Lokasi Anda',
                            style: TextStyle(
                              fontSize: 18,
                              height: 1.25,
                              fontWeight: FontWeight.w600,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                        if (active)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.eruptionBg,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: tokens.eruptionBorder),
                            ),
                            child: Text(
                              'SIMULASI',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: tokens.eruptionText,
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      primary ??
                          (loading
                              ? 'Mengambil perkiraan alamat...'
                              : 'Alamat belum dapat ditampilkan.'),
                      key: const ValueKey('device-location-street'),
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    if (loading && primary != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Memperbarui alamat...',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                    if (error != null)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              error!,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.4,
                                color: tokens.warningText,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: loading ? null : onRetryArea,
                            style: TextButton.styleFrom(
                              foregroundColor: tokens.accent,
                            ),
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
          Divider(color: tokens.line, height: 14),
          Text(
            active
                ? '${RanahSimulationController.locationLabel} · '
                      '${location.latitude.toStringAsFixed(5)}, '
                      '${location.longitude.toStringAsFixed(5)}'
                : accuracy == null
                ? 'Akurasi perangkat: tidak tersedia'
                : 'Akurasi perangkat: sekitar ±${accuracy.round()} meter${lowAccuracy ? ' · akurasi rendah' : ''}',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: active
                  ? tokens.eruptionText
                  : lowAccuracy
                  ? tokens.warningText
                  : tokens.textSecondary,
            ),
          ),
          Material(
            color: Colors.transparent,
            child: ExpansionTile(
              title: Text(
                'Detail lokasi',
                style: TextStyle(color: tokens.textPrimary),
              ),
              iconColor: tokens.accent,
              collapsedIconColor: tokens.textSecondary,
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final detail in addressDetails)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '${detail.$1}: ${detail.$2}',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                Text(
                  'Koordinat: ${location.latitude.toStringAsFixed(6)}, ${location.longitude.toStringAsFixed(6)}',
                  key: const ValueKey('device-location-coordinates'),
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: tokens.textSecondary,
                  ),
                ),
                Text(
                  'Lokasi diukur: ${location.measuredAt == null ? 'waktu tidak tersedia' : _formatDate(location.measuredAt!)}',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: tokens.textMuted,
                  ),
                ),
                if (area?.source != null && area!.source!.trim().isNotEmpty)
                  Text(
                    'Sumber alamat: ${area!.source}',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: tokens.textMuted,
                    ),
                  ),
                if (area?.retrievedAt != null)
                  Text(
                    'Alamat diperbarui: ${_formatDate(area!.retrievedAt!)}',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: tokens.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('refresh-device-location'),
              onPressed: locationLoading ? null : onRefreshLocation,
              icon: locationLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              label: Text(
                locationLoading ? 'Memperbarui lokasi...' : 'Perbarui Lokasi',
              ),
              style: TextButton.styleFrom(foregroundColor: tokens.accent),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Alamat perkiraan · © OpenStreetMap contributors · ODbL',
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: tokens.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String? _usableAddress(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
      final compact = constraints.maxWidth < 460 || largeText;
      final titleContent = Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: context.ranah.accentSoft,
              borderRadius: BorderRadius.circular(RanahRadii.sm),
              border: Border.all(
                color: context.ranah.accent.withValues(alpha: .4),
              ),
            ),
            child: Icon(icon, color: context.ranah.accent, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                    color: context.ranah.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: context.ranah.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
      if (trailing == null) return titleContent;
      if (compact) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            titleContent,
            Align(alignment: Alignment.centerRight, child: trailing),
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: titleContent),
          trailing!,
        ],
      );
    },
  );
}

class _NearbyVolcanoList extends StatelessWidget {
  const _NearbyVolcanoList({
    required this.area,
    required this.areaLoading,
    required this.areaError,
    required this.location,
    required this.records,
    required this.isLoading,
    required this.error,
    required this.onRetry,
    required this.onOpenReport,
  });

  final BrowserAdministrativeArea? area;
  final bool areaLoading;
  final String? areaError;
  final BrowserLocation location;
  final List<GunungRecord> records;
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;
  final ValueChanged<GunungRecord> onOpenReport;

  @override
  Widget build(BuildContext context) {
    final simulation = RanahSimulationScope.maybeOf(context);
    final active = simulation?.isActive == true;
    final province = active
        ? RanahSimulationController.province
        : area?.province;
    if (areaLoading && province == null) {
      return const _UnavailableCard(
        icon: Icons.hourglass_top,
        title: 'Mengidentifikasi provinsi...',
        description: 'Daftar gunung akan difilter setelah wilayah tersedia.',
      );
    }
    if (province == null || province.isEmpty) {
      return _UnavailableCard(
        icon: Icons.landscape_outlined,
        title: 'Provinsi belum diidentifikasi.',
        description: areaError ?? 'Daftar gunung tidak ditampilkan sampai provinsi tersedia dari perkiraan alamat.',
      );
    }
    if (isLoading && records.isEmpty) {
      return const LoadingSkeleton();
    }
    if (error != null && records.isEmpty) {
      return _UnavailableCard(
        icon: Icons.cloud_off,
        title: 'Daftar gunung belum dapat dimuat.',
        description: error!,
        action: TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
        ),
      );
    }
    final items = volcanoesForProvince(
      records: records,
      province: province,
      origin: location,
    );
    if (items.isEmpty) {
      return _UnavailableCard(
        icon: Icons.search_off,
        title: 'Belum ada data gunung untuk $province.',
        description: 'Data ini mengikuti kecocokan nama wilayah yang tersedia; bukan pernyataan bahwa wilayah bebas bahaya.',
        action: error == null
            ? null
            : TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (active)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Provinsi: $province (Simulasi)',
              style: TextStyle(fontSize: 13, color: context.ranah.eruptionText),
            ),
          ),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _NearbyVolcanoCard(
              item: item,
              onTap: () => onOpenReport(item.record),
            ),
          ),
        if (error != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Perbarui data gunung'),
            ),
          ),
      ],
    );
  }
}

class _NearbyVolcanoCard extends StatelessWidget {
  const _NearbyVolcanoCard({required this.item, required this.onTap});
  final NearbyVolcano item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final record = item.record;
    final region = [
      record.kabupaten,
      record.provinsi,
    ].where((value) => value != null && value.trim().isNotEmpty).join(', ');
    return Container(
      decoration: BoxDecoration(
        color: context.ranah.surface,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        border: Border.all(color: context.ranah.line),
        boxShadow: context.ranah.elevation,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        child: ListTile(
          key: ValueKey('map-volcano-${record.id}'),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 5,
          ),
          leading: CircleAvatar(
            backgroundColor: context.ranah.accentSoft,
            child: Icon(Icons.landscape_outlined, color: context.ranah.accent),
          ),
          title: Text(
            record.nama,
            style: TextStyle(
              fontSize: 18,
              height: 1.25,
              color: context.ranah.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (region.isNotEmpty)
                Text(
                  region,
                  style: TextStyle(
                    color: context.ranah.textSecondary,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              if (item.distanceKm case final distance?)
                Text(
                  'Jarak garis lurus: ${distance.toStringAsFixed(1)} km',
                  style: TextStyle(
                    color: context.ranah.textPrimary,
                    fontSize: 14,
                    height: 1.4,
                  ),
                )
              else
                Text(
                  'Jarak tidak ditampilkan: koordinat belum terverifikasi.',
                  style: TextStyle(
                    color: context.ranah.textPrimary,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              if (record.statusAktivitas?.trim().isNotEmpty == true)
                Text(
                  'Status tercatat: ${record.statusAktivitas}',
                  style: TextStyle(
                    color: context.ranah.textPrimary,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              if (record.waktuPengambilan != null)
                Text(
                  'Data diambil: ${_formatDate(record.waktuPengambilan!)}',
                  style: TextStyle(
                    color: context.ranah.textMuted,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
            ],
          ),
          trailing: Icon(Icons.open_in_new, color: context.ranah.textSecondary),
          onTap: onTap,
        ),
      ),
    );
  }
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

// ignore: unused_element
class _OsmMapStatus extends StatelessWidget {
  const _OsmMapStatus({
    required this.loading,
    required this.error,
    required this.featureCount,
    required this.onRetry,
  });

  final bool loading;
  final String? error;
  final int featureCount;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Memuat referensi OpenStreetMap...',
                softWrap: true,
                style: TextStyle(
                  color: context.ranah.textSecondary,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (error != null) {
      return _UnavailableCard(
        icon: Icons.cloud_off,
        title: 'Referensi OSM tidak tersedia.',
        description: error!,
        action: TextButton.icon(
          key: const ValueKey('retry-map-osm'),
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
          style: TextButton.styleFrom(foregroundColor: context.ranah.accent),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Text(
        featureCount == 0
            ? 'Belum ada fitur peta pendukung untuk ditampilkan.'
            : '$featureCount titik referensi peta ditampilkan; bukan daftar fasilitas evakuasi terverifikasi.',
        style: TextStyle(fontSize: 11, color: context.ranah.textSecondary),
      ),
    );
  }
}

class _UnavailableCard extends StatelessWidget {
  const _UnavailableCard({
    required this.icon,
    required this.title,
    required this.description,
    this.action,
  });

  final IconData icon;
  final String title;
  final String description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        border: Border.all(color: tokens.line),
        boxShadow: tokens.elevation,
      ),
      child: Row(
        children: [
          Icon(icon, color: tokens.accent, size: 22),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                Text(
                  description,
                  style: TextStyle(fontSize: 12, color: tokens.textSecondary),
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

enum _HazardFinding { indicated, notIndicated, uncertain, unavailable }

extension on _HazardFinding {
  IconData get icon => switch (this) {
    _HazardFinding.indicated => Icons.warning_rounded,
    _HazardFinding.notIndicated => Icons.check_circle_rounded,
    _HazardFinding.uncertain => Icons.help_outline_rounded,
    _HazardFinding.unavailable => Icons.cloud_off_rounded,
  };

  String get label => switch (this) {
    _HazardFinding.indicated => 'Terindikasi pada data yang diperiksa',
    _HazardFinding.notIndicated => 'Tidak terindikasi pada data yang diperiksa',
    _HazardFinding.uncertain => 'Belum dapat dipastikan',
    _HazardFinding.unavailable => 'Data sementara tidak dapat dimuat',
  };
}

class _HazardResultCard extends StatelessWidget {
  const _HazardResultCard({
    required this.icon,
    required this.title,
    required this.summary,
    required this.finding,
    required this.details,
    required this.detailsKey,
  });

  final IconData icon;
  final String title;
  final String summary;
  final _HazardFinding finding;
  final List<String> details;
  final Key detailsKey;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final findingColor = switch (finding) {
      _HazardFinding.indicated => tokens.eruptionText,
      _HazardFinding.notIndicated => tokens.safeText,
      _HazardFinding.uncertain => tokens.warningText,
      _HazardFinding.unavailable => tokens.textMuted,
    };
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RanahRadii.md),
        border: Border.all(color: tokens.line),
        boxShadow: tokens.elevation,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, color: tokens.accent, size: 22),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(finding.icon, color: findingColor, size: 16),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        finding.label,
                        style: TextStyle(
                          color: findingColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    summary,
                    style: TextStyle(
                      fontSize: 12,
                      color: tokens.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
                if (details.isNotEmpty)
                  Material(
                    color: Colors.transparent,
                    child: ExpansionTile(
                      key: detailsKey,
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: const EdgeInsets.only(bottom: 8),
                      minTileHeight: 40,
                      title: Text(
                        'Detail Sumber',
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      collapsedTextColor: tokens.textPrimary,
                      textColor: tokens.textPrimary,
                      iconColor: tokens.accent,
                      collapsedIconColor: tokens.textSecondary,
                      children: [
                        for (final detail in details)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: SelectableText(
                                detail,
                                style: TextStyle(
                                  color: tokens.textSecondary,
                                  fontSize: 11,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VolcanoHazardCard extends StatelessWidget {
  const _VolcanoHazardCard({
    required this.result,
    required this.locationUncertain,
  });

  final HazardAnalysisResult result;
  final bool locationUncertain;

  @override
  Widget build(BuildContext context) {
    final volcano = result.volcano;
    final finding = volcano.status == 'layanan_gagal'
        ? _HazardFinding.unavailable
        : locationUncertain
        ? _HazardFinding.uncertain
        : volcano.status == 'hasil_tersedia'
        ? _HazardFinding.indicated
        : _HazardFinding.uncertain;
    final summary = switch (volcano.status) {
      'hasil_tersedia' when locationUncertain => 'Koordinat nominal beririsan dengan poligon KRB BIG, tetapi akurasi lokasi rendah atau tidak tersedia.',
      'hasil_tersedia' => 'Titik yang diperiksa beririsan dengan poligon KRB BIG. Ini kajian spasial, bukan peringatan aktif.',
      'di_luar_cakupan_layer' => 'Lokasi di luar cakupan layer yang diperiksa. Ini bukan bukti bahwa lokasi aman.',
      'layanan_gagal' => 'Data KRB sementara tidak dapat dimuat.',
      'no_data' => 'Data KRB untuk lokasi ini belum ditemukan. Ini bukan bukti bahwa lokasi aman.',
      _ => 'Informasi kawasan rawan gunung api belum dapat ditentukan.',
    };
    final lines = <String>[volcano.explanation];
    for (final feature in volcano.features) {
      lines.add(
        '${feature.volcanoName} · ${feature.zone} · Tahun peta ${feature.mapYear ?? 'tidak tersedia'} · ID fitur ${feature.sourceFeatureId}',
      );
    }
    if (volcano.source.isNotEmpty) lines.add('Sumber: ${volcano.source}');
    if (volcano.sourceUrl.isNotEmpty) lines.add(volcano.sourceUrl);
    if (volcano.method.isNotEmpty) lines.add('Metode: ${volcano.method}');
    if (result.analyzedAt != null) {
      lines.add('Waktu analisis: ${_formatDate(result.analyzedAt!)}');
    }
    if (volcano.limitations.isNotEmpty) {
      lines.add('Batasan: ${volcano.limitations}');
    }
    return _HazardResultCard(
      icon: Icons.landscape_rounded,
      title: 'Kawasan Rawan Gunung Api',
      summary: summary,
      finding: finding,
      details: lines,
      detailsKey: const ValueKey('hazard-details-krb'),
    );
  }
}

class _RasterHazardCard extends StatelessWidget {
  const _RasterHazardCard({
    required this.icon,
    required this.label,
    required this.result,
    required this.analyzedAt,
    required this.locationUncertain,
  });

  final IconData icon;
  final String label;
  final RasterHazardResult result;
  final DateTime? analyzedAt;
  final bool locationUncertain;

  @override
  Widget build(BuildContext context) {
    final summary = switch (result.status) {
      'klasifikasi_belum_diverifikasi' => 'Nilai data tersedia, tetapi klasifikasi bahaya tidak tersedia dan tidak disimpulkan.',
      'no_data' =>
        'Data untuk lokasi ini belum tersedia. Ini tidak berarti lokasi aman.',
      'titik_di_luar_cakupan' => 'Lokasi berada di luar cakupan data. Ini bukan penilaian bahwa lokasi aman.',
      'layanan_bermasalah' => 'Layanan data sementara tidak dapat dimuat.',
      'belum_dianalisis' => 'Data belum dianalisis.',
      _ => 'Tingkat bahaya untuk lokasi ini belum dapat ditentukan.',
    };
    final finding = result.status == 'layanan_bermasalah'
        ? _HazardFinding.unavailable
        : _HazardFinding.uncertain;
    final details = <String>[result.explanation];
    if (result.classification != null) {
      details.add('Klasifikasi: ${result.classification}');
    }
    if (result.pixelValue != null) {
      details.add('Nilai piksel raster (mentah): ${result.pixelValue}');
    }
    if (result.dataset != null) details.add('Dataset: ${result.dataset}');
    if (result.valueType != null) {
      details.add('Jenis nilai: ${result.valueType}');
    }
    if (result.dataType != null) {
      details.add('Tipe raster: ${result.dataType}');
    }
    if (result.methodologyUrl != null) {
      details.add('Metodologi: ${result.methodologyUrl}');
    }
    if (result.queryMethod != null) {
      details.add('Metode: ${result.queryMethod}');
    }
    if (result.source != null) details.add('Sumber: ${result.source}');
    if (result.sourceUrl != null) details.add(result.sourceUrl!);
    if (result.year != null) details.add('Tahun data: ${result.year}');
    if (result.pixelSizeMeters != null) {
      details.add('Ukuran piksel: ${result.pixelSizeMeters} m');
    }
    if (result.spatialReference != null) {
      details.add('Sistem koordinat data: ${result.spatialReference}');
    }
    if (analyzedAt != null) {
      details.add('Waktu analisis: ${_formatDate(analyzedAt!)}');
    }
    if (result.limitations != null) {
      details.add('Batasan: ${result.limitations}');
    }
    return _HazardResultCard(
      icon: icon,
      title: label,
      summary: locationUncertain
          ? '$summary Akurasi lokasi rendah atau tidak tersedia; hasil titik tidak dapat dipastikan.'
          : summary,
      finding: finding,
      details: details,
      detailsKey: ValueKey('hazard-details-${_hazardKey(label)}'),
    );
  }
}

String _hazardKey(String label) => switch (label) {
  'Tsunami' => 'tsunami',
  'Banjir' => 'banjir',
  'Gempa Bumi' => 'gempa',
  _ => 'gunung-api',
};

class _MapTag extends StatelessWidget {
  const _MapTag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xB80A2140),
      borderRadius: BorderRadius.circular(RanahRadii.xs),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: .4,
      ),
    ),
  );
}

/// Keeps map consent dialogs readable despite the app's light/dark theme.
class _RanahConsentDialog extends StatelessWidget {
  const _RanahConsentDialog({
    required this.title,
    required this.content,
    required this.actions,
  });

  final Widget title;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return AlertDialog(
      backgroundColor: tokens.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RanahRadii.md),
        side: BorderSide(color: tokens.lineStrong),
      ),
      titleTextStyle: TextStyle(
        color: tokens.textPrimary,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
      contentTextStyle: TextStyle(
        color: tokens.textSecondary,
        fontSize: 14,
        height: 1.45,
      ),
      title: title,
      content: content,
      actionsAlignment: MainAxisAlignment.end,
      actionsOverflowAlignment: OverflowBarAlignment.end,
      actionsOverflowDirection: VerticalDirection.down,
      actionsOverflowButtonSpacing: RanahSpacing.sm,
      actionsPadding: const EdgeInsets.fromLTRB(
        RanahSpacing.lg,
        0,
        RanahSpacing.lg,
        RanahSpacing.lg,
      ),
      actions: actions,
    );
  }
}
