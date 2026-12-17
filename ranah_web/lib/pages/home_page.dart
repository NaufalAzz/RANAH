import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../services/browser_geolocation.dart';
import '../services/notifications_repository.dart';

import '../data/emergency_contacts.dart';
import '../data/home_stories.dart';
import '../models/gunung_data.dart';
import '../widgets/home_story_image.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    required this.onStoryTap,
    this.onOpenContacts,
    this.onAllNews,
    this.onMap,
    this.onGuide,
    this.onActivity,
    this.onWeather,
    this.forecastRepository,
    this.stories = const [],
    this.volcanoes = const [],
    this.volcanoLoading = false,
    this.volcanoError,
    this.heroTopInset = 20,
    this.isLoading = false,
    this.error,
    this.onRetry,
    super.key,
  });

  final ValueChanged<HomeStory> onStoryTap;
  final VoidCallback? onOpenContacts;
  final VoidCallback? onAllNews;
  final VoidCallback? onMap, onGuide, onActivity, onWeather;
  final BmkgForecastRepository? forecastRepository;
  final List<HomeStory> stories;
  final List<GunungRecord> volcanoes;
  final bool volcanoLoading;
  final String? volcanoError;
  final double heroTopInset;
  final bool isLoading;
  final String? error;
  final VoidCallback? onRetry;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _weatherService = RanahOpenMeteoService();
  RanahWeatherPlace? _manualPlace;
  bool? _simActive;
  String? _simPointKey;
  bool _simInitialized = false;
  Future<HomeForecast>? _forecast;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final simulation = RanahSimulationScope.maybeOf(context);
    final active = simulation?.isActive == true;
    final key = active
        ? '${simulation!.simulatedUserPosition.latitude.toStringAsFixed(4)}:'
              '${simulation.simulatedUserPosition.longitude.toStringAsFixed(4)}'
        : null;
    if (!_simInitialized) {
      _simActive = active;
      _simPointKey = key;
      _simInitialized = true;
      if (widget.onWeather != null) _forecast = _loadWeather();
      return;
    }
    if (active != _simActive || key != _simPointKey) {
      _simActive = active;
      _simPointKey = key;
      if (widget.onWeather != null) {
        _forecast = _loadWeather(forceRefresh: true);
      }
    }
  }

  Future<RanahWeatherPlace> _manualOrGpsPlace() async {
    if (_manualPlace != null) return _manualPlace!;
    final saved = await readSavedRanahWeatherPlace();
    if (saved?.source == RanahWeatherPlaceSource.manual) {
      _manualPlace = saved;
      return saved!;
    }
    return resolveGpsRanahWeatherPlace(
      locate: () async {
        final fix = await readBrowserLocation();
        return (fix.latitude, fix.longitude);
      },
    );
  }

  Future<HomeForecast> _loadWeather({bool forceRefresh = false}) async {
    final simulation = RanahSimulationScope.maybeOf(context);
    final sim = simulation?.isActive == true ? simulation : null;
    final place = sim != null
        ? RanahWeatherPlace(
            latitude: sim.simulatedUserPosition.latitude,
            longitude: sim.simulatedUserPosition.longitude,
            label: sim.simulatedAddress,
            province: RanahSimulationController.province,
            source: RanahWeatherPlaceSource.simulation,
          )
        : await _manualOrGpsPlace();
    final bundle = await _weatherService.load(
      place,
      forceRefresh: forceRefresh,
    );
    if (bundle != null) return HomeForecast.fromWeather(bundle);
    return _loadForecast(
      widget.forecastRepository ?? NotificationsRepository(),
    );
  }

  Future<void> _pickLocation() async {
    final place = await showRanahWeatherPlacePicker(
      context,
      useGps: () async {
        try {
          final fix = await readBrowserLocation();
          final resolved = await reverseGeocodeRanahWeatherPlace(
            fix.latitude,
            fix.longitude,
          );
          return resolved ??
              coordinateRanahWeatherPlace(
                fix.latitude,
                fix.longitude,
                source: RanahWeatherPlaceSource.gps,
              );
        } catch (_) {
          return null;
        }
      },
    );
    if (place == null || !mounted) return;
    _manualPlace = place;
    await saveRanahWeatherPlace(place);
    if (!mounted) return;
    setState(() {
      _forecast = _loadWeather(forceRefresh: true);
    });
  }

  Future<HomeForecast> _loadForecast(BmkgForecastRepository repository) async {
    final areas = await repository.loadWeatherAreas();
    if (areas.isEmpty) {
      return const HomeForecast.notice('Belum ada wilayah prakiraan BMKG.');
    }
    final savedArea = await readSelectedWeatherArea();
    final area = areas.firstWhere(
      (value) => value.adm4 == savedArea,
      orElse: () => areas.first,
    );
    final forecast = await repository.loadWeatherForecast(area.adm4);
    if (forecast.area.adm4.isNotEmpty && forecast.area.adm4 != area.adm4) {
      throw const FormatException('Kode wilayah prakiraan tidak cocok.');
    }
    final location = '${area.village}, ${area.city}';
    if (forecast.intervals.isEmpty) {
      return HomeForecast.notice(
        '$location · ${forecast.status == 'prakiraan_kedaluwarsa' ? 'Prakiraan kedaluwarsa' : 'Prakiraan belum tersedia'}',
      );
    }
    final now = DateTime.now();
    final intervals =
        forecast.intervals.where((value) => value.utcTime.isAfter(now)).toList()
          ..sort((a, b) => a.utcTime.compareTo(b.utcTime));
    if (intervals.isEmpty) {
      return HomeForecast.notice('$location · Prakiraan kedaluwarsa');
    }
    final interval = intervals.first;
    final next = intervals.skip(1).firstOrNull;
    final periods = <HomeForecastPeriod>[
      for (final value in intervals)
        (
          time: value.localTime,
          condition: value.condition,
          temperature: value.temperature,
        ),
    ];
    return HomeForecast(
      location: location,
      areaLabel: _areaLabel(area.city, area.province),
      condition: interval.condition,
      temperature: interval.temperature,
      humidity: interval.humidity,
      windSpeed: interval.windSpeed,
      nextTime: next?.localTime,
      nextCondition: next?.condition,
      nextTemperature: next?.temperature,
      updatedAt: forecast.analysisAt,
      isStale: forecast.isStale,
      days: homeForecastDays(periods),
      periods: periods,
    );
  }

  String _areaLabel(String city, String province) {
    final name = city.replaceFirst(
      RegExp(r'^(Kota|Kabupaten|Kab\.)\s+', caseSensitive: false),
      '',
    );
    final region = province.toLowerCase() == 'sumatera barat'
        ? 'Sumbar'
        : province;
    return '$name, $region';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      color: tokens.pageBg,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LandscapeIntro(
              onMap: widget.onMap,
              onGuide: widget.onGuide,
              topInset: widget.heroTopInset,
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 64),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      HomeWeatherStrip(
                        forecast: _forecast,
                        onTap: widget.onWeather,
                        onPickLocation: _pickLocation,
                      ),
                      const SizedBox(height: 16),
                      _BentoGrid(
                        volcanoes: widget.volcanoes,
                        volcanoState: widget.volcanoLoading
                            ? 'Memuat status gunung…'
                            : widget.volcanoError != null
                            ? 'Status gunung belum dapat dimuat.'
                            : 'Belum ada status gunung.',
                        onMap: widget.onMap,
                        onActivity: widget.onActivity,
                        onOpenContacts: widget.onOpenContacts,
                      ),
                      const SizedBox(height: 52),
                      _NewsPreview(
                        stories: widget.stories,
                        isLoading: widget.isLoading,
                        error: widget.error,
                        onRetry: widget.onRetry,
                        onStoryTap: widget.onStoryTap,
                        onAllNews: widget.onAllNews,
                      ),
                      const SizedBox(height: 36),
                      Text(
                        'Foto Bromo-Tengger: Indra Bastari · CC BY 2.0 · '
                        'Garis pantai: Natural Earth.',
                        style: TextStyle(color: tokens.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BentoGrid extends StatelessWidget {
  const _BentoGrid({
    required this.volcanoes,
    required this.volcanoState,
    required this.onMap,
    required this.onActivity,
    required this.onOpenContacts,
  });

  final List<GunungRecord> volcanoes;
  final String volcanoState;
  final VoidCallback? onMap, onActivity, onOpenContacts;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const gap = 16.0;
        if (width < 760 || MediaQuery.textScalerOf(context).scale(16) > 16) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MapTile(onMap: onMap, height: 320),
              const SizedBox(height: gap),
              _VolcanoTile(
                volcanoes: volcanoes,
                volcanoState: volcanoState,
                onTap: onActivity,
              ),
              const SizedBox(height: gap),
              _ContactsTile(onOpenContacts: onOpenContacts),
            ],
          );
        }
        // IntrinsicHeight makes the map exactly as tall as the stacked side
        // tiles, so edges align without magic heights that clip content.
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 3, child: _MapTile(onMap: onMap)),
              const SizedBox(width: gap),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _VolcanoTile(
                      volcanoes: volcanoes,
                      volcanoState: volcanoState,
                      onTap: onActivity,
                    ),
                    const SizedBox(height: gap),
                    _ContactsTile(onOpenContacts: onOpenContacts),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MapTile extends StatelessWidget {
  const _MapTile({required this.onMap, this.height});

  final VoidCallback? onMap;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return SizedBox(
      height: height,
      child: RanahGlassBentoCard(
        onTap: onMap,
        padding: EdgeInsets.zero,
        radius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionLabel('PETA RISIKO'),
                  const SizedBox(height: 6),
                  Text(
                    'Peta Risiko & Simulasi Rute',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 19,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Zona bahaya, titik kumpul, dan simulasi rute.',
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              // Positioned.fill keeps the map out of intrinsic sizing, so the
              // row height follows the right column and the map stretches to it.
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const Positioned.fill(child: EvacuationMapPreview()),
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: FilledButton.icon(
                      onPressed: onMap,
                      icon: const Icon(Icons.arrow_outward_rounded, size: 15),
                      label: const Text('Buka peta'),
                      style: FilledButton.styleFrom(
                        backgroundColor: tokens.accent,
                        foregroundColor: tokens.onAccent,
                        minimumSize: const Size(44, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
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
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: context.ranah.textMuted,
      fontSize: 10.5,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.5,
    ),
  );
}

class _ContactsTile extends StatelessWidget {
  const _ContactsTile({required this.onOpenContacts});

  final VoidCallback? onOpenContacts;

  @override
  Widget build(BuildContext context) {
    final contacts = emergencyContacts
        .where(
          (contact) => contact.numberVerified && contact.dialNumbers.isNotEmpty,
        )
        .toList();
    final primary = contacts.firstOrNull;
    final secondary = contacts.skip(1).take(2).toList();
    return RanahGlassBentoCard(
      padding: EdgeInsets.zero,
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const _SectionLabel('Kontak Darurat'),
            const SizedBox(height: 8),
            if (primary != null) _PrimaryContactRow(contact: primary),
            if (secondary.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final contact in secondary)
                    _SecondaryContactChip(contact: contact),
                  if (onOpenContacts != null)
                    _ContactsLink(onTap: onOpenContacts!),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PrimaryContactRow extends StatelessWidget {
  const _PrimaryContactRow({required this.contact});

  final EmergencyContactSample contact;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      animationDuration: Duration.zero,
      color: tokens.blendColor(
        RanahThemeTokens.light.surface,
        RanahThemeTokens.dark.surfaceRaised,
      ),
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => confirmContactDial(
          context,
          name: contact.organization,
          numbers: contact.dialNumbers,
          source: _contactSource(contact),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
          child: Row(
            children: [
              Icon(Icons.call_rounded, size: 17, color: tokens.accentWarm),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  contact.displayNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 24,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.6,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  contact.organization,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              HomeContactActions(
                repository: contactRepository,
                primaryNumber: contact.dialNumbers.first,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SecondaryContactChip extends StatelessWidget {
  const _SecondaryContactChip({required this.contact});

  final EmergencyContactSample contact;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      color: tokens.surface,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => confirmContactDial(
          context,
          name: contact.organization,
          numbers: contact.dialNumbers,
          source: _contactSource(contact),
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: tokens.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  contact.organization,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  contact.displayNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactsLink extends StatelessWidget {
  const _ContactsLink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Material(
      color: tokens.accentSoft,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  'Daftar Kontak Lengkap',
                  style: TextStyle(
                    color: tokens.accent,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.arrow_outward_rounded, size: 12, color: tokens.accent),
            ],
          ),
        ),
      ),
    );
  }
}

String _contactSource(EmergencyContactSample contact) =>
    '${contact.sourceTitle} (${contact.sourceOrganization}), '
    'diakses ${contact.sourceAccessedAt}.\n${contact.sourceUrl}';

class _VolcanoTile extends StatelessWidget {
  const _VolcanoTile({
    required this.volcanoes,
    required this.volcanoState,
    required this.onTap,
  });

  final List<GunungRecord> volcanoes;
  final String volcanoState;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final levels = volcanoes
        .map((v) => v.activityLevel)
        .whereType<int>()
        .toList();
    final highest = levels.isEmpty
        ? null
        : levels.reduce((a, b) => a > b ? a : b);
    final (label, dot, ink) = switch (highest) {
      4 => ('Level IV · Awas', tokens.eruption, tokens.eruptionText),
      3 => ('Level III · Siaga', tokens.watch, tokens.watchText),
      2 => ('Level II · Waspada', tokens.warning, tokens.warningText),
      1 => ('Level I · Normal', tokens.safe, tokens.safeText),
      _ => ('Level belum tersedia', tokens.textMuted, tokens.textSecondary),
    };
    return RanahGlassBentoCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(child: _SectionLabel('AKTIVITAS GUNUNG API')),
                Icon(
                  Icons.arrow_outward_rounded,
                  size: 14,
                  color: tokens.textMuted,
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (volcanoes.isEmpty)
              Text(
                volcanoState,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              )
            else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${volcanoes.length}',
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontSize: 30,
                                height: 1,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -1,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(
                                  'Gunung Dipantau',
                                  style: TextStyle(
                                    color: tokens.textSecondary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Icon(Icons.circle, size: 6, color: dot),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: ink,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: const SizedBox(
                      width: 84,
                      height: 58,
                      child: EvacuationMapPreview(showLegend: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              HomeVolcanoSummary(
                levels: levels,
                total: volcanoes.length,
                source: volcanoes
                    .map((v) => v.sumberData)
                    .whereType<String>()
                    .where((value) => value.isNotEmpty)
                    .toSet()
                    .firstOrNull,
                sampledAt: volcanoes
                    .map((v) => v.waktuPengambilan)
                    .whereType<DateTime>()
                    .fold<DateTime?>(
                      null,
                      (latest, time) => latest == null || time.isAfter(latest)
                          ? time
                          : latest,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NewsPreview extends StatelessWidget {
  const _NewsPreview({
    required this.stories,
    required this.isLoading,
    required this.error,
    required this.onRetry,
    required this.onStoryTap,
    required this.onAllNews,
  });

  final List<HomeStory> stories;
  final bool isLoading;
  final String? error;
  final VoidCallback? onRetry;
  final ValueChanged<HomeStory> onStoryTap;
  final VoidCallback? onAllNews;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final preview = stories
        .where((story) => story.edition == NewsEdition.latest)
        .take(3)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Berita terbaru',
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
              ),
            ),
            if (onAllNews != null)
              TextButton.icon(
                onPressed: onAllNews,
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: const Text('Lihat semua berita'),
                style: TextButton.styleFrom(
                  foregroundColor: tokens.accent,
                  minimumSize: const Size(48, 44),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        if (error != null)
          _NewsMessage(message: 'Berita belum dapat dimuat.', onRetry: onRetry)
        else if (isLoading)
          const LoadingSkeleton()
        else if (preview.isEmpty)
          Text(
            'Belum ada berita terbaru.',
            style: TextStyle(color: tokens.textSecondary, fontSize: 14),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900 && preview.length > 1;
              if (!wide) {
                return Column(
                  children: [
                    for (final (index, story) in preview.indexed) ...[
                      if (index > 0) const SizedBox(height: 12),
                      _NewsBentoCard(
                        story: story,
                        onTap: () => onStoryTap(story),
                      ),
                    ],
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, story) in preview.indexed) ...[
                      if (index > 0) const SizedBox(width: 16),
                      Expanded(
                        child: _NewsBentoCard(
                          story: story,
                          onTap: () => onStoryTap(story),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

class _NewsBentoCard extends StatelessWidget {
  const _NewsBentoCard({required this.story, required this.onTap});

  final HomeStory story;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahGlassBentoCard(
      onTap: onTap,
      radius: 18,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _NewsArtwork(story: story),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  story.category.toUpperCase(),
                  style: TextStyle(
                    color: tokens.accentWarm,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  story.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 16.5,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.2,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        story.dateLabel,
                        style: TextStyle(
                          color: tokens.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.arrow_outward_rounded,
                      size: 15,
                      color: tokens.accent,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsArtwork extends StatelessWidget {
  const _NewsArtwork({required this.story});

  final HomeStory story;

  @override
  Widget build(BuildContext context) {
    final url = story.imageUrl?.trim() ?? '';
    final asset = story.heroImage ?? story.image;
    if (url.isEmpty && asset.trim().isEmpty) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: HomeStoryImage(
        story: story,
        assetPath: asset,
        fit: BoxFit.cover,
        width: double.infinity,
        height: 150,
      ),
    );
  }
}

class _NewsMessage extends StatelessWidget {
  const _NewsMessage({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Row(
      children: [
        Icon(Icons.cloud_off_outlined, size: 18, color: tokens.textMuted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: TextStyle(color: tokens.textSecondary, fontSize: 13),
          ),
        ),
        if (onRetry != null)
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(foregroundColor: tokens.accent),
            child: const Text('Coba lagi'),
          ),
      ],
    );
  }
}
