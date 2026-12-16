import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../services/browser_geolocation.dart';
import '../services/notifications_repository.dart';

/// Open-Meteo weather dashboard: 7 real days, 24 hourly slots per day.
class WeatherPage extends StatefulWidget {
  const WeatherPage({
    required this.onBack,
    this.repository,
    this.bmkgWarning,
    super.key,
  });

  final VoidCallback onBack;
  final BmkgForecastRepository? repository;
  final String? bmkgWarning;

  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends State<WeatherPage> {
  final _service = RanahOpenMeteoService();
  RanahWeatherBundle? _bundle;
  HomeForecast? _forecast;
  RanahWeatherPlace? _manualPlace;
  int _day = 0;
  bool _loading = true;
  String? _error;
  bool? _simActive;
  String? _simPointKey;
  bool _simInitialized = false;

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
      _load(initial: true);
      return;
    }
    if (active != _simActive || key != _simPointKey) {
      _simActive = active;
      _simPointKey = key;
      _load(forceRefresh: true);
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

  Future<void> _load({bool forceRefresh = false, bool initial = false}) async {
    if (initial) {
      _loading = true;
      _error = null;
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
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
    final bundle = await _service.load(place, forceRefresh: forceRefresh);
    if (!mounted) return;
    if (bundle == null) {
      final fallback = await _bmkgFallback();
      if (!mounted) return;
      setState(() {
        _bundle = null;
        _forecast = fallback;
        _loading = false;
        _error = fallback.hasData ? null : fallback.notice;
      });
      return;
    }
    setState(() {
      _bundle = bundle;
      _forecast = HomeForecast.fromWeather(bundle);
      _loading = false;
      _day = 0;
    });
  }

  Future<HomeForecast> _bmkgFallback() async {
    final repository = widget.repository ?? NotificationsRepository();
    try {
      final areas = await repository.loadWeatherAreas();
      if (areas.isEmpty) {
        return const HomeForecast.notice('Prakiraan BMKG belum tersedia.');
      }
      final saved = await readSelectedWeatherArea();
      final area = areas.firstWhere(
        (value) => value.adm4 == saved,
        orElse: () => areas.first,
      );
      final forecast = await repository.loadWeatherForecast(area.adm4);
      final intervals =
          forecast.intervals
              .where((value) => value.utcTime.isAfter(DateTime.now()))
              .toList()
            ..sort((a, b) => a.utcTime.compareTo(b.utcTime));
      if (intervals.isEmpty) {
        return HomeForecast.notice(
          '${area.village}, ${area.city} · Prakiraan BMKG belum tersedia.',
        );
      }
      final periods = <HomeForecastPeriod>[
        for (final value in intervals)
          (
            time: value.localTime,
            condition: value.condition,
            temperature: value.temperature,
          ),
      ];
      final first = intervals.first;
      return HomeForecast(
        location: '${area.village}, ${area.city}',
        areaLabel: '${area.city}, ${area.province}',
        condition: first.condition,
        temperature: first.temperature,
        humidity: first.humidity,
        windSpeed: first.windSpeed,
        updatedAt: forecast.analysisAt,
        isStale: forecast.isStale,
        days: homeForecastDays(periods),
        periods: periods,
      );
    } catch (_) {
      return const HomeForecast.notice(
        'Prakiraan Open-Meteo dan BMKG belum dapat dimuat.',
      );
    }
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
    if (mounted) await _load(forceRefresh: true);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final forecast = _forecast;
    final bundle = _bundle;
    final days = bundle?.days ?? const <RanahWeatherDay>[];
    final selected = days.isEmpty ? 0 : _day.clamp(0, days.length - 1);
    final day = days.isEmpty ? null : days[selected];
    final hours = bundle?.hoursForDay(selected) ?? const <RanahWeatherHour>[];
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final simulation = RanahSimulationScope.maybeOf(context);
    final simActive = simulation?.isActive == true;
    final alert = CriticalAlertScope.maybeOf(context)?.current;
    final realWarning =
        alert != null && alert.source?.toLowerCase().contains('bmkg') == true
        ? alert
        : null;
    return Scaffold(
      backgroundColor: tokens.pageBg,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              onBack: widget.onBack,
              location: forecast?.location,
              updatedAt: forecast?.updatedAt,
              simulated: forecast?.simulated == true,
              loading: _loading,
              onPick: _pickLocation,
              onRefresh: () => _load(forceRefresh: true),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  scale > 1.15 ? 16 : 24,
                  8,
                  scale > 1.15 ? 16 : 24,
                  32,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1360),
                    child: _loading && forecast == null
                        ? const Padding(
                            padding: EdgeInsets.only(top: 80),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        : forecast == null || !forecast.hasData
                        ? _Notice(
                            message:
                                _error ?? 'Prakiraan cuaca belum tersedia.',
                            onRetry: () => _load(forceRefresh: true),
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final wide = constraints.maxWidth >= 1024;
                              final hero = _HeroPanel(
                                forecast: forecast,
                                day: day,
                              );
                              final left = Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  hero,
                                  const SizedBox(height: 18),
                                  _WarningCard(
                                    active: simActive || realWarning != null,
                                    simulated: simActive,
                                    title: simActive
                                        ? RanahSimulationController.alerts[1]
                                        : realWarning?.title ??
                                              widget.bmkgWarning,
                                    summary: simActive
                                        ? 'Peringatan cuaca dan sebaran abu '
                                              'vulkanik untuk wilayah sekitar '
                                              'Gunung Marapi. Data ini bagian '
                                              'dari mode simulasi.'
                                        : realWarning?.summary,
                                    region: realWarning?.region,
                                  ),
                                  const SizedBox(height: 18),
                                  _DetailCard(
                                    bundle: bundle,
                                    forecast: forecast,
                                    scale: scale,
                                  ),
                                  const SizedBox(height: 18),
                                  _SourceLine(forecast: forecast),
                                ],
                              );
                              final right = Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _DailyCard(
                                    days: days,
                                    selected: selected,
                                    scale: scale,
                                    onSelect: (index) =>
                                        setState(() => _day = index),
                                  ),
                                  const SizedBox(height: 18),
                                  _HourlyCard(
                                    day: day,
                                    hours: hours,
                                    selected: selected,
                                    scale: scale,
                                  ),
                                ],
                              );
                              if (!wide) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    left,
                                    const SizedBox(height: 18),
                                    right,
                                  ],
                                );
                              }
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 42, child: left),
                                  const SizedBox(width: 20),
                                  Expanded(flex: 58, child: right),
                                ],
                              );
                            },
                          ),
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

class _Header extends StatelessWidget {
  const _Header({
    required this.onBack,
    required this.location,
    required this.updatedAt,
    required this.simulated,
    required this.loading,
    required this.onPick,
    required this.onRefresh,
  });

  final VoidCallback onBack;
  final String? location;
  final DateTime? updatedAt;
  final bool simulated;
  final bool loading;
  final VoidCallback onPick;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final stamp = updatedAt == null
        ? null
        : 'Diperbarui ${_clock(updatedAt!)} WIB';
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1360),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 4),
          child: Row(
            children: [
              IconButton(
                onPressed: onBack,
                tooltip: 'Kembali',
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              const SizedBox(width: 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Cuaca',
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.3,
                      ),
                    ),
                    if (simulated)
                      Text(
                        'SIMULASI · titik KRB Gunung Marapi',
                        style: TextStyle(
                          color: tokens.eruptionText,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    else if (stamp != null)
                      Text(
                        stamp,
                        style: TextStyle(color: tokens.textMuted, fontSize: 11),
                      ),
                  ],
                ),
              ),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              Flexible(
                child: TextButton.icon(
                  onPressed: onPick,
                  icon: const Icon(Icons.place_outlined, size: 17),
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: Text(
                      location ?? 'Pilih lokasi',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: onRefresh,
                tooltip: 'Muat ulang cuaca',
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({required this.forecast, required this.day});

  final HomeForecast forecast;
  final RanahWeatherDay? day;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final low = day?.low.round();
    final high = day?.high.round();
    return RanahGlassBentoCard(
      translucent: true,
      radius: 22,
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: RanahLivingWeatherSky(
                        condition: forecast.condition,
                        isDay: forecast.isDay,
                        intensity: RanahSkyIntensity.fullScreen,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          RepaintBoundary(
                            child: RanahWeatherIcon(
                              condition: forecast.condition,
                              size: 50,
                              isDay: forecast.isDay,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  forecast.location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: tokens.textSecondary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  forecast.condition,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: tokens.textPrimary,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 14,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.end,
                        children: [
                          Text(
                            forecast.temperature == null
                                ? '--°'
                                : '${forecast.temperature!.round()}°',
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: scale > 1.2 ? 56 : 68,
                              height: 1,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -3,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          if (low != null && high != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                '$low° ↓ · $high° ↑',
                                style: TextStyle(
                                  color: tokens.textSecondary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Container(
              decoration: BoxDecoration(
                color: tokens.surface.withValues(alpha: .94),
                border: Border(top: BorderSide(color: tokens.line)),
              ),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 18),
              child: _Telemetry(forecast: forecast, scale: scale),
            ),
          ],
        ),
      ),
    );
  }
}

class _Telemetry extends StatelessWidget {
  const _Telemetry({required this.forecast, required this.scale});

  final HomeForecast forecast;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final metrics = [
      _MetricData(
        'Terasa',
        forecast.feelsLike == null ? '-' : '${forecast.feelsLike!.round()}°C',
      ),
      _MetricData(
        'Kelembapan',
        forecast.humidity == null ? '-' : '${forecast.humidity}%',
      ),
      _MetricData(
        'Angin',
        forecast.windSpeed == null
            ? '-'
            : '${forecast.windSpeed!.toStringAsFixed(1)} km/j',
      ),
      _MetricData(
        'Curah hujan',
        forecast.precipitation == null
            ? '-'
            : '${forecast.precipitation!.toStringAsFixed(1)} mm',
      ),
      _MetricData(
        'Tutupan awan',
        forecast.cloudCover == null ? '-' : '${forecast.cloudCover}%',
      ),
      _MetricData('Peluang hujan', '${forecast.precipitationProbability}%'),
    ];
    final columns = scale >= 1.25 ? 2 : 3;
    final rows = <Widget>[];
    for (var start = 0; start < metrics.length; start += columns) {
      if (rows.isNotEmpty) {
        rows.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: tokens.line),
          ),
        );
      }
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = start; i < start + columns; i++)
              Expanded(
                child: i < metrics.length
                    ? _Metric(metric: metrics[i])
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

class _MetricData {
  const _MetricData(this.label, this.value);

  final String label;
  final String value;
}

class _Metric extends StatelessWidget {
  const _Metric({required this.metric});

  final _MetricData metric;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          metric.label,
          style: TextStyle(
            color: tokens.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          metric.value,
          style: TextStyle(
            color: tokens.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _WarningCard extends StatelessWidget {
  const _WarningCard({
    required this.active,
    required this.simulated,
    required this.title,
    required this.summary,
    required this.region,
  });

  final bool active;
  final bool simulated;
  final String? title;
  final String? summary;
  final String? region;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final border = active ? tokens.eruptionBorder : tokens.line;
    final tint = active ? tokens.eruptionBg : tokens.surfaceSubtle;
    final ink = active ? tokens.eruptionText : tokens.safe;
    return RanahGlassBentoCard(
      radius: 18,
      background: tint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: active ? tokens.eruption.withValues(alpha: .14) : null,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: border),
                ),
                child: Icon(
                  active
                      ? Icons.warning_amber_rounded
                      : Icons.verified_outlined,
                  size: 17,
                  color: ink,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Peringatan Dini Cuaca · BMKG',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (simulated)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.eruptionBg,
                    border: Border.all(color: tokens.eruptionBorder),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'SIMULASI',
                    style: TextStyle(
                      color: tokens.eruptionText,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .4,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (!active) ...[
            Text(
              'Tidak ada peringatan dini aktif',
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Belum ada peringatan cuaca ekstrem BMKG untuk wilayah ini.',
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ] else ...[
            Text(
              title ?? 'Peringatan cuaca ekstrem BMKG',
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
            if ((summary ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                summary!,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ],
            if ((region ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Wilayah: ${region!}',
                style: TextStyle(color: tokens.textMuted, fontSize: 11),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({
    required this.bundle,
    required this.forecast,
    required this.scale,
  });

  final RanahWeatherBundle? bundle;
  final HomeForecast forecast;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final now = bundle?.now;
    final place = bundle?.place;
    final pills = <Widget>[
      if (now?.surfacePressure != null)
        _Pill(label: 'Tekanan', value: '${now!.surfacePressure!.round()} hPa'),
      if (now?.dewPoint != null)
        _Pill(label: 'Titik embun', value: '${now!.dewPoint!.round()}°C'),
      if (now?.uvIndex != null)
        _Pill(label: 'Indeks UV', value: _uvLabel(now!.uvIndex!)),
      _Pill(
        label: 'Lokasi aktif',
        value:
            '${place?.label ?? forecast.location} · '
            '${_coords(place?.latitude, place?.longitude)}'
            '${place?.isSimulated == true ? ' · Simulasi' : ''}',
      ),
    ];
    return RanahGlassBentoCard(
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Detail Atmosfer & Lokasi',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          if (scale >= 1.25)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < pills.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  pills[i],
                ],
              ],
            )
          else ...[
            for (var i = 0; i < pills.length; i += 2) ...[
              if (i > 0) const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: pills[i]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: i + 1 < pills.length
                          ? pills[i + 1]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tokens.surfaceRaised,
        border: Border.all(color: tokens.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: tokens.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyCard extends StatelessWidget {
  const _DailyCard({
    required this.days,
    required this.selected,
    required this.scale,
    required this.onSelect,
  });

  final List<RanahWeatherDay> days;
  final int selected;
  final double scale;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahGlassBentoCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '7 Hari · Prakiraan Harian',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Pilih hari untuk melihat detail per jam',
            style: TextStyle(color: tokens.textMuted, fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          if (days.isEmpty)
            Text(
              'Prakiraan harian belum tersedia.',
              style: TextStyle(color: tokens.textSecondary, fontSize: 12),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final inline = constraints.maxWidth >= 600 && scale <= 1.15;
                final tiles = [
                  for (var i = 0; i < days.length; i++)
                    _DayTile(
                      day: days[i],
                      days: days,
                      index: i,
                      selected: i == selected,
                      scale: scale,
                      onTap: () => onSelect(i),
                    ),
                ];
                if (!inline) {
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final tile in tiles)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: SizedBox(
                              width: (104 * scale).clamp(104, 168),
                              child: tile,
                            ),
                          ),
                      ],
                    ),
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < tiles.length; i++)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: i == tiles.length - 1 ? 0 : 6,
                            ),
                            child: tiles[i],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({
    required this.day,
    required this.days,
    required this.index,
    required this.selected,
    required this.scale,
    required this.onTap,
  });

  final RanahWeatherDay day;
  final List<RanahWeatherDay> days;
  final int index;
  final bool selected;
  final double scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final segment = _rangeSegment(day, days);
    final wet = day.precipitationProbabilityMax >= 15;
    return Material(
      color: selected ? tokens.accentSoft : tokens.surfaceRaised,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        hoverColor: tokens.surfaceSubtle,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? tokens.accent : tokens.line,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _dayLabel(day.date, index),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? tokens.accent : tokens.textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: RepaintBoundary(
                  child: RanahWeatherIcon(
                    condition: day.condition,
                    size: 26,
                    isDay: true,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${day.low.round()}° – ${day.high.round()}°',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 7),
              SizedBox(
                height: 5,
                child: Row(
                  children: [
                    Expanded(flex: segment.$1, child: const SizedBox.shrink()),
                    Expanded(
                      flex: segment.$2,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          gradient: LinearGradient(
                            colors: [tokens.accent, tokens.accentWarm],
                          ),
                        ),
                      ),
                    ),
                    Expanded(flex: segment.$3, child: const SizedBox.shrink()),
                  ],
                ),
              ),
              const SizedBox(height: 7),
              Text(
                wet
                    ? '${day.precipitationProbabilityMax}% Hujan'
                    : day.condition,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: wet ? _rainInk : tokens.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HourlyCard extends StatelessWidget {
  const _HourlyCard({
    required this.day,
    required this.hours,
    required this.selected,
    required this.scale,
  });

  final RanahWeatherDay? day;
  final List<RanahWeatherHour> hours;
  final int selected;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final label = day == null
        ? 'Hari Ini'
        : selected == 0
        ? 'Hari Ini'
        : _longDayLabel(day!.date);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return RanahGlassBentoCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Per jam · $label (24 jam)',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -.2,
            ),
          ),
          const SizedBox(height: 12),
          if (hours.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'Rincian per jam belum tersedia.',
                style: TextStyle(color: tokens.textSecondary, fontSize: 12),
              ),
            )
          else
            AnimatedSwitcher(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeOutCubic,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [...previous, ?current],
              ),
              child: Column(
                key: ValueKey('hours-$selected'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < hours.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: tokens.line),
                    _HourRow(hour: hours[i], scale: scale),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _HourRow extends StatelessWidget {
  const _HourRow({required this.hour, required this.scale});

  final RanahWeatherHour hour;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final time = _clock(hour.time);
    final width = 84 + 20 * (scale - 1).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: BoxDecoration(
        color: hour.isNow ? tokens.accentSoft : null,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          SizedBox(
            width: width,
            child: Text(
              hour.isNow ? 'Sekarang' : time,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: hour.isNow ? tokens.accent : tokens.textSecondary,
                fontSize: 12,
                fontWeight: hour.isNow ? FontWeight.w700 : FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          RepaintBoundary(
            child: RanahWeatherIcon(
              condition: hour.condition,
              size: 23,
              isDay: hour.isDay,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              hour.condition,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: tokens.textSecondary, fontSize: 12.5),
            ),
          ),
          if (hour.precipitationProbability >= 15)
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Text(
                '${hour.precipitationProbability}%',
                style: const TextStyle(
                  color: _rainInk,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          SizedBox(
            width: 48,
            child: Text(
              '${hour.temperature.round()}°',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceLine extends StatelessWidget {
  const _SourceLine({required this.forecast});

  final HomeForecast forecast;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final stamp = forecast.updatedAt == null
        ? null
        : 'Diperbarui ${_clock(forecast.updatedAt!)} WIB';
    final source = forecast.sourceLabel == 'Open-Meteo'
        ? 'Prakiraan: Open-Meteo · Peringatan Dini: BMKG'
        : 'Sumber: BMKG';
    return Text(
      stamp == null ? source : '$source · $stamp',
      style: TextStyle(color: tokens.textMuted, fontSize: 11, height: 1.4),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahGlassBentoCard(
      radius: 20,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, color: tokens.textMuted, size: 28),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: tokens.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 14),
          FilledButton.tonal(
            onPressed: onRetry,
            child: const Text('Muat ulang'),
          ),
        ],
      ),
    );
  }
}

const _rainInk = Color(0xFF4FB3E8);

/// Segment of the 7-day temperature span, as (leading, bar, trailing) flex.
(int, int, int) _rangeSegment(RanahWeatherDay day, List<RanahWeatherDay> days) {
  var low = day.low;
  var high = day.high;
  for (final item in days) {
    if (item.low < low) low = item.low;
    if (item.high > high) high = item.high;
  }
  final span = high - low < .1 ? 1.0 : high - low;
  final start = ((day.low - low) / span * 84).round().clamp(0, 84);
  final width = ((day.high - day.low) / span * 84).round().clamp(
    10,
    100 - start,
  );
  return (start, width, 100 - start - width);
}

String _uvLabel(double index) {
  final value = index.round();
  final band = switch (value) {
    <= 2 => 'Rendah',
    <= 5 => 'Sedang',
    <= 7 => 'Tinggi',
    <= 10 => 'Sangat tinggi',
    _ => 'Ekstrem',
  };
  return '$band ($value)';
}

String _coords(double? lat, double? lon) {
  if (lat == null || lon == null) return 'lokasi tidak diketahui';
  return '${lat.toStringAsFixed(3)}, ${lon.toStringAsFixed(3)}';
}

String _clock(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';

String _dayLabel(DateTime date, int index) {
  if (index == 0) return 'Hari Ini';
  const names = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${names[date.weekday - 1]} ${date.day} ${months[date.month - 1]}';
}

String _longDayLabel(DateTime date) {
  const names = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return '${names[date.weekday - 1]}, ${date.day} ${months[date.month - 1]}';
}
