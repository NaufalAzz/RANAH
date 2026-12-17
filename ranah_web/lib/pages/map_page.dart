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

typedef BrowserLocationReader = Future<BrowserLocation> Function();
typedef MapOsmReferenceLoader = Future<OsmAssemblyPointDataset> Function();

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
  final _advisor = RanahEvacuationAdvisorService();

  late final _hazardRepository =
      widget.hazardAnalysisRepository ?? HazardAnalysisRepository();
  RanahResolvedMapLocation? _active;
  BrowserLocation? _fix;
  EruptionAssessment? _mapAssessment;
  String? _exposed;
  String? _krbKey;
  bool _picking = false, _locationLoading = false;
  int _generation = 0, _gpsRequest = 0;
  RanahSimulationController? _session;
  bool get _sim => _session?.isActive == true;
  List<GunungRecord> get _records =>
      widget.gunung.isNotEmpty ? widget.gunung : _overviewRecords;
  String? _status(String key) => _sim && key == 'marapi'
      ? RanahSimulationController.status
      : _records
            .where((r) => normalizeVolcanoName(r.nama) == key)
            .firstOrNull
            ?.statusAktivitas;
  @override
  void dispose() {
    _advisor.dispose();
    if (widget.hazardAnalysisRepository == null) _hazardRepository.close();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _session = RanahSimulationScope.maybeOf(context);
    if (_sim || _active?.source != RanahMapLocationSource.manual) _sync();
  }

  @override
  void didUpdateWidget(MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentLocation != widget.currentLocation) _sync();
  }

  void _sync() {
    final fix = widget.currentLocation;
    final point = _sim
        ? _session!.simulatedUserPosition
        : fix == null
        ? null
        : LatLng(fix.latitude, fix.longitude);
    if (point != null &&
        (_active?.position != point ||
            (_active?.source == RanahMapLocationSource.simulation) != _sim)) {
      resolveMapLocation(
        _sim
            ? BrowserLocation(
                latitude: point.latitude,
                longitude: point.longitude,
              )
            : fix!,
        _sim ? RanahMapLocationSource.simulation : RanahMapLocationSource.gps,
        restore: true,
      );
    } else if (point == null && _active?.source == RanahMapLocationSource.gps) {
      _generation++;
      _active = null;
      _fix = null;
      _krbKey = null;
      _advisor.clear();
    }
    if (_sim) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _sim && _session!.takeEvacuationRequest()) {
          _analyzeEvacuation();
        }
      });
    }
  }

  void _analyzeEvacuation() {
    final value = _active;
    if (value == null) return;
    _advisor.analyze(
      origin: value.position,
      source: value.source,
      readStatus: (key) async {
        var known = _status(key);
        if (known == null && widget.volcanoLoader != null) {
          final records = await widget.volcanoLoader!();
          known = records
              .where((r) => normalizeVolcanoName(r.nama) == key)
              .firstOrNull
              ?.statusAktivitas;
        }
        String? recommendation;
        try {
          final name = volcanoReference(key)?.name;
          if (name != null) {
            recommendation = (await _loadSiagaGuide(name)).recommendation;
          }
        } catch (_) {
          /* Radius falls back to the PVMBG level baseline. */
        }
        return (status: known, recommendation: recommendation);
      },
    );
  }

  void _pick() {
    _gpsRequest++;
    setState(() {
      _locationLoading = false;
      _picking = !_picking;
    });
    final target = _advisor.mapKey.currentContext;
    if (_picking && target != null) {
      Scrollable.ensureVisible(target, alignment: .25);
    }
  }

  void _select(LatLng point) {
    if (_sim) {
      setState(() => _picking = false);
      _session!.select(point);
      return;
    }
    resolveMapLocation(
      BrowserLocation(latitude: point.latitude, longitude: point.longitude),
      RanahMapLocationSource.manual,
    );
  }

  Future<void> _findLocation() async {
    if (_sim) {
      _pick();
      return;
    }
    final request = ++_gpsRequest;
    _advisor.clear();
    setState(() {
      _locationLoading = true;
      _picking = false;
    });
    try {
      final fix = await widget.locationReader().timeout(
        const Duration(seconds: 22),
      );
      if (!mounted || request != _gpsRequest) return;
      if (!fix.isValid) {
        throw const BrowserLocationException(
          BrowserLocationFailure.unavailable,
        );
      }
      resolveMapLocation(fix, RanahMapLocationSource.gps);
    } catch (e) {
      if (!mounted || request != _gpsRequest) return;
      setState(() => _locationLoading = false);
      _showMessage(
        _locationError(
          e is BrowserLocationException
              ? e.failure
              : e is TimeoutException
              ? BrowserLocationFailure.timeout
              : BrowserLocationFailure.unavailable,
        ),
      );
    }
  }

  void resolveMapLocation(
    BrowserLocation location,
    RanahMapLocationSource source, {
    bool restore = false,
  }) {
    final generation = ++_generation;
    _gpsRequest++;
    _advisor.clear();
    final point = LatLng(location.latitude, location.longitude);
    final start = _sim && point == RanahSimulationController.start;
    setState(() {
      _fix = location;
      _picking = false;
      _locationLoading = false;
      _mapAssessment = null;
      _exposed = null;
      _krbKey = null;
      _active = RanahResolvedMapLocation(
        position: point,
        source: source,
        accuracyMeters: source == RanahMapLocationSource.gps
            ? location.accuracyMeters
            : null,
        displayAddress: start ? 'Batu Palano, Sungai Pua, Agam' : null,
        detailAddress: start ? RanahSimulationController.address : null,
        province: _sim ? RanahSimulationController.province : null,
        isResolvingAddress: !start,
      );
    });
    if (source == RanahMapLocationSource.gps && !restore) {
      widget.onAreaChanged(null);
      widget.onLocationChanged(location);
      updateContactRegion(null, null);
    }
    if (!restore && !_sim && _records.isEmpty && !widget.gunungLoading) {
      widget.onRetryGunung();
    }
    if (!start) {
      _address(
        location,
        generation,
        restore && !_sim ? widget.currentArea : null,
      );
    }
    _check(location, generation);
  }

  Future<void> _address(
    BrowserLocation point,
    int generation,
    BrowserAdministrativeArea? cached,
  ) async {
    BrowserAdministrativeArea? area = cached;
    try {
      area ??= await widget
          .areaLookup(point)
          .timeout(const Duration(seconds: 12));
    } catch (_) {
      /* Coordinates remain available. */
    }
    if (!mounted || generation != _generation) return;
    String join(List<String?> parts) => parts
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .join(', ');
    final label = join([
      area?.village ?? area?.locality ?? area?.street,
      area?.district,
      area?.regency,
    ]);
    final detail = join([
      area?.street,
      area?.district,
      area?.regency,
      area?.province,
    ]);
    setState(
      () => _active = _active!.copyWith(
        displayAddress: label.isEmpty ? area?.province : label,
        detailAddress: detail.isEmpty ? area?.displayName : detail,
        province: area?.province,
        isResolvingAddress: false,
      ),
    );
    if (_active!.source == RanahMapLocationSource.gps && cached == null) {
      widget.onAreaChanged(area);
      updateContactRegion(area?.regency, area?.province);
    }
  }

  Future<void> _check(BrowserLocation location, int generation) async {
    final value = _active!;
    final local =
        await RanahEvacuationAdvisorService.inspectPoint(value.position)
            .then<({String name, String? zone, bool covered})?>(
              (v) => v,
              onError: (_) => null,
            );
    if (!mounted || generation != _generation) return;
    if (local != null && local.covered) {
      setState(() => _krbKey = normalizeVolcanoName(local.name));
    }
    final simulated = _sim;
    if (simulated) {
      final v = local;
      _exposed = v?.zone == null ? null : v!.name;
      setState(
        () => _mapAssessment = assessEruptionLocation(
          spatialStatus: v?.covered != true
              ? 'unknown'
              : v!.zone == null
              ? 'no_data'
              : 'hasil_tersedia',
          features: [
            if (v?.zone != null)
              EruptionKrbFeature(volcanoName: v!.name, zone: v.zone!),
          ],
          reports: const [],
          accuracyMeters: null,
          simulatedPoint: true,
        ),
      );
    }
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
      if (!mounted || generation != _generation) return;
      if (features.isEmpty && local?.zone != null) {
        features.add(
          EruptionKrbFeature(volcanoName: local!.name, zone: local.zone!),
        );
      }
      _exposed = features.firstOrNull?.volcanoName;
      final reports = <SiagaGuide>[];
      for (final name in features.map((f) => f.volcanoName).toSet()) {
        try {
          reports.add(await _loadSiagaGuide(name));
        } catch (_) {
          /* Unknown status remains unknown. */
        }
      }
      final assessment = assessEruptionLocation(
        spatialStatus: features.isNotEmpty
            ? 'hasil_tersedia'
            : spatial.volcano.status,
        features: features,
        reports: reports,
        accuracyMeters: value.accuracyMeters,
        simulatedPoint: value.source != RanahMapLocationSource.gps,
      );

      if (mounted && generation == _generation) {
        setState(() => _mapAssessment = assessment);
      }
    } catch (_) {
      if (simulated) return;
      final v = local;
      if (!mounted || generation != _generation) return;
      _exposed = v?.zone == null ? null : v!.name;
      setState(
        () => _mapAssessment = assessEruptionLocation(
          spatialStatus: v?.zone == null ? 'unknown' : 'hasil_tersedia',
          features: [
            if (v?.zone != null)
              EruptionKrbFeature(volcanoName: v!.name, zone: v.zone!),
          ],
          reports: const [],
          accuracyMeters: value.accuracyMeters,
          simulatedPoint: value.source != RanahMapLocationSource.gps,
        ),
      );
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
    final fix = _fix!;
    final point = SiagaLocation(
      fix.latitude,
      fix.longitude,
      _active!.accuracyMeters,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SiagaLocationPage(
          autoLocate: true,
          manualPoint: _active!.source != RanahMapLocationSource.gps,
          initialAssessment: _mapAssessment,
          initialLocation: point,
          readLocation: () async => point,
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
      final contentWidth = width > 1360.0 ? 1360.0 : width;
      final horizontalInset = mobile ? 8.0 : 20.0;
      final viewportHeight = MediaQuery.sizeOf(context).height;
      final mapHeight = RanahMapLayout.heightFor(
        screenWidth: width,
        screenHeight: viewportHeight,
      );

      final t = context.ranah;
      final value = _active;
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final wide = width >= 1024 && scale < 1.30;
      final manual = value?.source == RanahMapLocationSource.manual;
      final dark = Theme.of(context).brightness == Brightness.dark;
      final primary = dark ? t.accent : const Color(0xff10283e);
      final ink = dark ? t.onAccent : Colors.white;
      final duration = MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220);
      Widget tile(
        String label,
        String subtitle,
        IconData icon,
        VoidCallback? tap, {
        Key? key,
        bool main = false,
        Color? rim,
      }) => RanahGlassBentoCard(
        key: key,
        onTap: tap,
        background: main ? primary : t.surface,
        padding: EdgeInsets.zero,
        child: Container(
          padding: EdgeInsets.all(width < 500 ? 10 : 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: rim == null ? null : Border.all(color: rim, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(icon, size: 20, color: main ? ink : rim ?? t.accent),
                  Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: main ? ink : t.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13,
                  color: main ? ink : t.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
      final tiles = [
        tile(
          _locationLoading ? 'Mencari Lokasi...' : 'Temukan Lokasi Saya',
          'Lihat gunung terdekat & rekomendasi erupsi',
          Icons.my_location,
          _locationLoading ? null : _findLocation,
          key: const ValueKey('find-device-location'),
          main: true,
        ),
        tile(
          'Atur Lokasi Manual',
          'Pilih titik di peta dengan analisis lengkap seperti GPS',
          Icons.touch_app_outlined,
          _pick,
          key: const ValueKey('simulate-point'),
          rim: manual || _picking ? t.info : null,
        ),
        tile(
          'Laporan Aktivitas Gunung',
          'Buka data aktivitas gunung dari RANAH',
          Icons.landscape_outlined,
          widget.onActivityTap,
        ),
        tile(
          'Mode Simulasi',
          'Ubah posisi dan status Marapi untuk sesi ini',
          Icons.shield_outlined,
          _session?.toggle,
          rim: _sim ? t.eruption : null,
        ),
      ];
      final columns = width >= 960 && scale < 1.25 ? 4 : 2;
      return RanahPageScrollLayout(
        maxContentWidth: contentWidth,
        horizontalInset: horizontalInset,
        title: _MapTitleBanner(maxContentWidth: contentWidth),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RanahFullBleed(
              key: _advisor.mapKey,
              height: mapHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _InteractiveMap(
                    key: ValueKey(value?.position),
                    advisor: _advisor,
                    krbKey: _krbKey,
                    location: manual ? null : _fix,
                    simulationPoint: manual ? _fix : null,
                    tilesEnabled: widget.tilesEnabled,
                    statuses: {
                      for (final r in _records)
                        normalizeVolcanoName(r.nama): r.statusAktivitas,
                      if (_sim) 'marapi': RanahSimulationController.status,
                    },
                    osmFeatures: const [],
                    selectedFeatureId: null,
                    route: null,
                    onFeatureTap: (_) {},
                    onVolcanoTap: _openOverviewReport,
                    onTap: _picking ? (_, p) => _select(p) : null,
                  ),
                  if (_picking)
                    Positioned(
                      top: 12,
                      left: 12,
                      right: 12,
                      child: Center(
                        child: RanahGlassBentoCard(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'Ketuk titik mana saja di peta untuk menentukan lokasi',
                              ),
                              TextButton(
                                onPressed: _pick,
                                child: const Text('Batal'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                const EruptionLevelLegend(),
                Text(
                  '© OpenStreetMap contributors · ODbL',
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                ),
              ],
            ),
            for (int i = 0; i < 4; i += columns)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (int j = i; j < i + columns; j++) ...[
                        if (j > i) const SizedBox(width: 12),
                        Expanded(child: tiles[j]),
                      ],
                    ],
                  ),
                ),
              ),
            AnimatedSize(
              duration: duration,
              alignment: Alignment.topCenter,
              child: value == null
                  ? const SizedBox.shrink()
                  : _workspace(
                      value,
                      wide,
                      width,
                      scale,
                      duration,
                      primary,
                      ink,
                    ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      );
    },
  );
  String? _estimatedProvince(LatLng point) {
    double best = 50000;
    String? province;
    for (final r in _records) {
      if (r.statusValidasiKoordinat != 'terverifikasi' ||
          r.latitude == null ||
          r.longitude == null ||
          r.provinsi == null) {
        continue;
      }
      final meters = const Distance()(point, LatLng(r.latitude!, r.longitude!));
      if (meters < best) {
        best = meters;
        province = r.provinsi;
      }
    }
    return province;
  }

  Widget _workspace(
    RanahResolvedMapLocation v,
    bool wide,
    double width,
    double scale,
    Duration duration,
    Color primary,
    Color ink,
  ) {
    final t = context.ranah;
    final gps = v.source == RanahMapLocationSource.gps;
    final a = _mapAssessment;
    final outside = a?.kind == EruptionAssessmentKind.noIntersection;
    final status = _exposed == null
        ? null
        : _status(normalizeVolcanoName(_exposed!)) ?? a?.guide?.status;
    final heading = TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      color: t.textPrimary,
    );
    final small = TextStyle(
      fontSize: 13,
      color: t.textSecondary,
      height: 1.5,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget badge(String label, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
    final coords =
        '${v.position.latitude.toStringAsFixed(4)}, ${v.position.longitude.toStringAsFixed(4)}';
    final meta = _sim
        ? 'Titik simulasi zona KRB Marapi'
        : !gps
        ? 'Titik pilihan manual'
        : v.accuracyMeters == null
        ? 'Akurasi tidak tersedia'
        : 'Akurasi ±${v.accuracyMeters!.round()} meter';
    final left = RanahGlassBentoCard(
      key: const ValueKey('current-device-location'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text('Lokasi Anda', style: heading),
              badge(
                v.sourceLabel,
                _sim
                    ? t.eruptionText
                    : gps
                    ? t.accent
                    : t.info,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            v.displayAddress ??
                (v.isResolvingAddress
                    ? 'Mengambil perkiraan alamat...'
                    : 'Alamat belum tersedia'),
            style: heading.copyWith(fontSize: 16),
          ),
          Text('Koordinat: $coords · $meta', style: small),
          if (!_sim && v.displayAddress != null)
            Text(
              'Alamat perkiraan · © OpenStreetMap contributors',
              style: small,
            ),
          if (!v.isResolvingAddress && v.displayAddress == null)
            TextButton(
              onPressed: () {
                setState(() => _active = v.copyWith(isResolvingAddress: true));
                _address(_fix!, _generation, null);
              },
              child: const Text('Coba Lagi'),
            ),
          Divider(color: t.line, height: 24),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Detail lokasi'),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (v.detailAddress != null &&
                  v.detailAddress != v.displayAddress)
                Text(v.detailAddress!, style: small),
              Text(
                'Koordinat: ${v.position.latitude.toStringAsFixed(6)}, ${v.position.longitude.toStringAsFixed(6)}',
                style: small,
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('refresh-device-location'),
              onPressed: gps ? _findLocation : _pick,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(
                gps
                    ? 'Perbarui Lokasi'
                    : _sim
                    ? 'Pindah Titik di Peta'
                    : 'Ganti Titik Manual',
              ),
            ),
          ),
        ],
      ),
    );
    final right = RanahGlassBentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: t.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Status KRB & Siaga Erupsi', style: heading),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              badge(
                a == null
                    ? 'Memeriksa KRB…'
                    : outside
                    ? '✓ DI LUAR ZONA BAHAYA KRB'
                    : a.zone == null
                    ? 'KRB BELUM TERKONFIRMASI'
                    : 'DI DALAM ZONA KRB · ${a.zone}',
                outside
                    ? t.accent
                    : a?.zone != null
                    ? t.eruptionText
                    : t.warningText,
              ),
              if (status != null) badge('$_exposed · $status', t.textPrimary),
            ],
          ),
          if (a != null) ...[
            const SizedBox(height: 12),
            Text(a.title, style: heading),
            Text(a.reason, style: small),
          ],
          const SizedBox(height: 16),
          Text(
            'Saat diminta, titik dalam KRB dikirim ke layanan jalan OSM. RANAH menerima koordinat perkiraan untuk panduan.',
            style: small,
          ),
          const SizedBox(height: 10),
          ListenableBuilder(
            listenable: _advisor,
            builder: (context, _) => Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: ink,
                  ),
                  onPressed: _advisor.isBusy || _locationLoading
                      ? null
                      : _analyzeEvacuation,
                  icon: _advisor.isBusy
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.route_outlined),
                  label: Text(
                    _advisor.isBusy
                        ? 'Menganalisis…'
                        : _advisor.hasResult
                        ? 'Perbarui Analisis'
                        : 'Tampilkan Jalur Evakuasi',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: a == null ? null : _openSiagaPreview,
                  icon: const Icon(Icons.shield_outlined),
                  label: const Text('Lihat Panduan'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final province =
        v.province ??
        (v.isResolvingAddress ? null : _estimatedProvince(v.position));
    final items = province == null
        ? <NearbyVolcano>[]
        : volcanoesForProvince(
            records: _records,
            province: province,
            origin: _fix!,
          );
    final n = width < 680
        ? 1
        : width >= 1024 && scale < 1.25
        ? 3
        : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 4, child: left),
              const SizedBox(width: 16),
              Expanded(flex: 6, child: right),
            ],
          )
        else ...[
          left,
          const SizedBox(height: 14),
          right,
        ],
        ListenableBuilder(
          listenable: _advisor,
          builder: (context, _) => AnimatedSize(
            duration: duration,
            alignment: Alignment.topCenter,
            child: !_advisor.hasResult
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: EvacuationPanel(
                      advisor: _advisor,
                      onAnalyze: _analyzeEvacuation,
                      desktop: wide,
                      resultsOnly: true,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 24),
        if (province == null && !v.isResolvingAddress)
          Text('Provinsi belum diidentifikasi.', style: small),
        if (province != null) ...[
          Text(
            'Gunung Terdekat · $province${v.province == null ? ' (perkiraan)' : ''}${_sim ? ' (Simulasi)' : ''}',
            style: heading,
          ),
          const SizedBox(height: 12),
          if (widget.gunungLoading)
            const LinearProgressIndicator()
          else if (widget.gunungError != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: widget.onRetryGunung,
                child: const Text('Perbarui data gunung'),
              ),
            )
          else if (items.isEmpty)
            Text('Belum ada data gunung untuk $province.', style: small),
          LayoutBuilder(
            builder: (context, c) => Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final item in items)
                  SizedBox(
                    width: (c.maxWidth - 14 * (n - 1)) / n,
                    child: Builder(
                      builder: (context) {
                        final r = item.record;
                        final level = _status(normalizeVolcanoName(r.nama));
                        return RanahGlassBentoCard(
                          key: ValueKey('map-volcano-${r.id}'),
                          onTap: () => widget.onOpenReport(r),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: t.accentSoft,
                                    child: Icon(
                                      Icons.landscape_outlined,
                                      color: t.accent,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(r.nama, style: heading),
                                        Text(
                                          [
                                            r.kabupaten,
                                            r.provinsi,
                                          ].whereType<String>().join(', '),
                                          style: small,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.north_east,
                                    size: 18,
                                    color: t.textSecondary,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Text(
                                item.distanceKm == null
                                    ? 'Jarak tidak ditampilkan: koordinat belum terverifikasi.'
                                    : 'Jarak garis lurus: ${item.distanceKm!.toStringAsFixed(1)} km',
                                style: small,
                              ),
                              const SizedBox(height: 8),
                              badge(
                                level ?? 'Status belum tersedia',
                                switch (eruptionActivityLevel(level)) {
                                  4 => t.eruptionText,
                                  3 || 2 => t.warningText,
                                  1 => t.accent,
                                  _ => t.textSecondary,
                                },
                              ),
                              if (r.waktuPengambilan != null)
                                Text(
                                  'Data diambil: ${_formatDate(r.waktuPengambilan!)}',
                                  style: small,
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _InteractiveMap extends StatelessWidget {
  const _InteractiveMap({
    required this.advisor,
    required this.krbKey,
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

  final RanahEvacuationAdvisorService advisor;
  final String? krbKey;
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
                      // Marker colors show activity level, independent of KRB zones.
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
                                onTap: onTap != null
                                    ? null
                                    : () => onVolcanoTap(volcano),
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
              EvacuationRoadLayer(
                advisor: advisor,
                krbKey: krbKey,
                simulatedPosition: active
                    ? session!.simulatedUserPosition
                    : null,
              ),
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

String _formatDate(DateTime value) {
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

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
