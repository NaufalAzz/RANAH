import 'package:flutter/material.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

import '../models/bmkg_notification.dart';
import '../services/notifications_repository.dart';

class WeatherPage extends StatefulWidget {
  const WeatherPage({required this.onBack, this.repository, super.key});

  final VoidCallback onBack;
  final BmkgForecastRepository? repository;

  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends State<WeatherPage> {
  late final BmkgForecastRepository _repository;
  List<BmkgWeatherArea> _areas = const [];
  BmkgWeatherForecast? _forecast;
  Object? _error;
  bool _loading = true;
  String? _areaId;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? NotificationsRepository();
    _load();
  }

  Future<void> _load([String? adm4]) async {
    if (_loading && _areas.isNotEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final areas = _areas.isEmpty
          ? await _repository.loadWeatherAreas()
          : _areas;
      if (areas.isEmpty) {
        throw const FormatException('Wilayah prakiraan belum tersedia.');
      }
      final savedArea = adm4 == null && _areaId == null
          ? await readSelectedWeatherArea()
          : null;
      final requested = adm4 ?? _areaId ?? savedArea;
      final target = areas
          .firstWhere(
            (area) => area.adm4 == requested,
            orElse: () => areas.first,
          )
          .adm4;
      if (!mounted) return;
      setState(() {
        _areas = areas;
        _areaId = target;
      });
      final forecast = await _repository.loadWeatherForecast(target);
      if (forecast.area.adm4.isNotEmpty && forecast.area.adm4 != target) {
        throw const FormatException('Kode wilayah prakiraan tidak cocok.');
      }
      if (!mounted) return;
      await saveSelectedWeatherArea(target);
      if (!mounted) return;
      setState(() {
        _forecast = forecast;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final forecast = _forecast;
    final now = DateTime.now();
    final intervals =
        (forecast?.intervals ?? const <BmkgWeatherInterval>[])
            .where((interval) => interval.utcTime.isAfter(now))
            .toList()
          ..sort((a, b) => a.utcTime.compareTo(b.utcTime));
    final periods = <HomeForecastPeriod>[
      for (final interval in intervals)
        (
          time: interval.localTime,
          condition: interval.condition,
          temperature: interval.temperature,
        ),
    ];
    final days = homeForecastDays(periods);
    return Scaffold(
      backgroundColor: tokens.pageBg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: RanahLivingWeatherSky(
              condition: _loading || _error != null
                  ? null
                  : intervals.firstOrNull?.condition,
              intensity: RanahSkyIntensity.fullScreen,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    tokens.pageBg.withValues(alpha: .28),
                    tokens.pageBg.withValues(alpha: .58),
                    tokens.pageBg,
                  ],
                  stops: const [0, .42, 1],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _Header(
                  onBack: widget.onBack,
                  areas: _areas,
                  areaId: _areaId,
                  onAreaChanged: _loading ? null : (value) => _load(value),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(28, 8, 28, 40),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1240),
                        child: _body(
                          context,
                          forecast,
                          intervals,
                          periods,
                          days,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    BmkgWeatherForecast? forecast,
    List<BmkgWeatherInterval> intervals,
    List<HomeForecastPeriod> periods,
    List<HomeForecastDay> days,
  ) {
    final tokens = context.ranah;
    if (_error != null || (!_loading && intervals.isEmpty)) {
      final expired =
          forecast?.status == 'prakiraan_kedaluwarsa' ||
          (forecast?.intervals.isNotEmpty ?? false);
      return RanahGlassBentoCard(
        translucent: true,
        radius: 22,
        padding: const EdgeInsets.all(28),
        child: Row(
          children: [
            Icon(Icons.cloud_off_outlined, color: tokens.textMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _error != null
                    ? 'Prakiraan cuaca belum dapat dimuat.'
                    : expired
                    ? 'Prakiraan BMKG kedaluwarsa. Belum ada pembaruan untuk wilayah ini.'
                    : 'Prakiraan BMKG belum tersedia untuk wilayah ini.',
                style: TextStyle(color: tokens.textSecondary, fontSize: 14),
              ),
            ),
            TextButton(
              onPressed: () => _load(),
              style: TextButton.styleFrom(foregroundColor: tokens.accent),
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }
    if (forecast == null || _loading) {
      return RanahGlassBentoCard(
        translucent: true,
        radius: 22,
        padding: const EdgeInsets.all(28),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: tokens.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Memuat prakiraan BMKG…',
                style: TextStyle(color: tokens.textSecondary, fontSize: 14),
              ),
            ),
          ],
        ),
      );
    }
    final primary = intervals.first;
    final hero = _HeroBlock(area: forecast.area, primary: primary, days: days);
    final telemetry = _TelemetryGrid(
      interval: primary,
      analysisAt: forecast.analysisAt,
    );
    final hourly = _HourlyCard(periods: periods);
    final daily = _DailyCard(days: days);
    final dashboard = LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 900) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              hero,
              const SizedBox(height: 18),
              telemetry,
              const SizedBox(height: 18),
              hourly,
              const SizedBox(height: 18),
              daily,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 40,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [hero, const SizedBox(height: 18), telemetry],
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              flex: 60,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [hourly, const SizedBox(height: 18), daily],
              ),
            ),
          ],
        );
      },
    );
    if (!forecast.isStale) return dashboard;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Menampilkan prakiraan BMKG yang tersimpan; data mungkin belum terbaru.',
            style: TextStyle(color: tokens.warningText),
          ),
        ),
        dashboard,
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.onBack,
    required this.areas,
    required this.areaId,
    required this.onAreaChanged,
  });

  final VoidCallback onBack;
  final List<BmkgWeatherArea> areas;
  final String? areaId;
  final ValueChanged<String>? onAreaChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final current = _currentArea();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded, size: 17),
            label: const Text('Kembali'),
            style: TextButton.styleFrom(
              foregroundColor: tokens.textPrimary,
              minimumSize: const Size(48, 44),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Prakiraan Cuaca',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -.2,
            ),
          ),
          const Spacer(),
          if (areas.length > 1 && onAreaChanged != null)
            Container(
              constraints: const BoxConstraints(maxWidth: 320),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: tokens.surface.withValues(alpha: .72),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.line),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: areaId,
                  isDense: true,
                  borderRadius: BorderRadius.circular(12),
                  dropdownColor: tokens.surfaceRaised,
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: tokens.textSecondary,
                  ),
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                  items: [
                    for (final area in areas)
                      DropdownMenuItem(
                        value: area.adm4,
                        child: Text(
                          area.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) onAreaChanged!(value);
                  },
                ),
              ),
            ),
          if (current != null && areas.length <= 1)
            Flexible(
              child: Text(
                current.label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: tokens.textSecondary, fontSize: 12.5),
              ),
            ),
        ],
      ),
    );
  }

  BmkgWeatherArea? _currentArea() {
    for (final area in areas) {
      if (area.adm4 == areaId) return area;
    }
    return null;
  }
}

class _HeroBlock extends StatelessWidget {
  const _HeroBlock({
    required this.area,
    required this.primary,
    required this.days,
  });

  final BmkgWeatherArea area;
  final BmkgWeatherInterval primary;
  final List<HomeForecastDay> days;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final firstDay = days.firstOrNull;
    return RanahGlassBentoCard(
      translucent: true,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(26, 24, 26, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            area.label,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      primary.temperature == null
                          ? '—'
                          : '${_degrees(primary.temperature)}°C',
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 76,
                        height: 1,
                        fontWeight: FontWeight.w300,
                        letterSpacing: -4,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _conditionLabel(primary.condition, primary.temperature),
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (firstDay != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Interval tersisa · Maks ${_degrees(firstDay.high)}° · Min ${_degrees(firstDay.low)}°',
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      'Prakiraan ${homeForecastTime(primary.localTime)} WIB',
                      style: TextStyle(color: tokens.textMuted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              RanahWeatherIcon(
                condition: primary.condition,
                size: 84,
                semanticLabel: primary.condition,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TelemetryGrid extends StatelessWidget {
  const _TelemetryGrid({required this.interval, required this.analysisAt});

  final BmkgWeatherInterval interval;
  final DateTime? analysisAt;

  @override
  Widget build(BuildContext context) {
    final analysisAt = this.analysisAt;
    final humidity = interval.humidity;
    final wind = interval.windSpeed;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 460;
        final cards = [
          _TelemetryCard(
            icon: Icons.water_drop_outlined,
            label: 'Kelembapan',
            value: humidity == null ? '—' : '$humidity%',
          ),
          _TelemetryCard(
            icon: Icons.air_rounded,
            label: 'Kecepatan Angin',
            value: wind == null ? '—' : '${wind.toStringAsFixed(1)} km/j',
          ),
          _TelemetryCard(
            icon: Icons.schedule_rounded,
            label: 'Prakiraan',
            value: '${homeForecastTime(interval.localTime)} WIB',
          ),
          _TelemetryCard(
            icon: Icons.verified_outlined,
            label: 'Sumber',
            value: analysisAt == null
                ? 'BMKG'
                : 'BMKG · ${homeForecastTime(analysisAt)}',
          ),
        ];
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final card in cards)
              SizedBox(
                width: wide
                    ? (constraints.maxWidth - 12) / 2
                    : constraints.maxWidth,
                child: card,
              ),
          ],
        );
      },
    );
  }
}

class _TelemetryCard extends StatelessWidget {
  const _TelemetryCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return RanahGlassBentoCard(
      translucent: true,
      radius: 18,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: tokens.textSecondary),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _HourlyCard extends StatelessWidget {
  const _HourlyCard({required this.periods});

  final List<HomeForecastPeriod> periods;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final next = periods.isEmpty ? null : periods.first;
    return RanahGlassBentoCard(
      translucent: true,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Prakiraan per 3 jam',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (next != null) ...[
            const SizedBox(height: 3),
            Text(
              '${homeForecastTime(next.time)}: ${_conditionLabel(next.condition, next.temperature)}',
              style: TextStyle(color: tokens.textSecondary, fontSize: 12),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 108,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: periods.length,
              separatorBuilder: (_, index) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final period = periods[index];
                return _HourlySlot(period: period);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HourlySlot extends StatelessWidget {
  const _HourlySlot({required this.period});

  final HomeForecastPeriod period;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    return Semantics(
      label:
          '${homeForecastTime(period.time)}, ${_conditionLabel(period.condition, period.temperature)}, ${_degrees(period.temperature)} derajat',
      child: Container(
        width: 76,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: tokens.surface.withValues(alpha: tokens.blend(.62, .34)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: tokens.line.withValues(alpha: .8)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              homeForecastTime(period.time).split(', ').last,
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            RanahWeatherIcon(
              condition: period.condition,
              size: 32,
              semanticLabel: period.condition,
            ),
            Text(
              '${_degrees(period.temperature)}°',
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyCard extends StatelessWidget {
  const _DailyCard({required this.days});

  final List<HomeForecastDay> days;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final lows = days.map((day) => day.low).whereType<double>();
    final highs = days.map((day) => day.high).whereType<double>();
    final min = lows.isEmpty ? null : lows.reduce((a, b) => a < b ? a : b);
    final max = highs.isEmpty ? null : highs.reduce((a, b) => a > b ? a : b);
    return RanahGlassBentoCard(
      translucent: true,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Prakiraan harian',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          for (final (index, day) in days.indexed) ...[
            if (index > 0) const SizedBox(height: 8),
            Row(
              children: [
                SizedBox(
                  width: 92,
                  child: Text(
                    '${homeForecastDayLabel(day.date)}, ${_dayMonth(day.date)}',
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                RanahWeatherIcon(
                  condition: day.condition,
                  size: 26,
                  semanticLabel: day.condition,
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 38,
                  child: Text(
                    '${_degrees(day.low)}°',
                    style: TextStyle(
                      color: tokens.textMuted,
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Expanded(
                  child: _RangeBar(
                    low: day.low,
                    high: day.high,
                    min: min,
                    max: max,
                  ),
                ),
                SizedBox(
                  width: 38,
                  child: Text(
                    '${_degrees(day.high)}°',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RangeBar extends StatelessWidget {
  const _RangeBar({
    required this.low,
    required this.high,
    required this.min,
    required this.max,
  });

  final double? low;
  final double? high;
  final double? min;
  final double? max;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final floor = min;
    final ceiling = max;
    final lowValue = low;
    final highValue = high;
    final span = floor != null && ceiling != null ? ceiling - floor : 0.0;
    final start = floor == null || lowValue == null || span <= 0
        ? 0.0
        : ((lowValue - floor) / span).clamp(0.0, 1.0);
    final end = floor == null || highValue == null || span <= 0
        ? 1.0
        : ((highValue - floor) / span).clamp(start, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return SizedBox(
            height: 5,
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: tokens.line.withValues(alpha: .55),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                Positioned(
                  left: start * width,
                  width: ((end - start) * width).clamp(8.0, width),
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      gradient: LinearGradient(
                        colors: [tokens.info, tokens.accentWarm],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

String _degrees(double? value) =>
    value == null || !value.isFinite ? '—' : '${value.round()}';

String _conditionLabel(String? condition, double? temperature) {
  final label = (condition ?? '').trim();
  if (label.isEmpty) return '—';
  return temperature == null || !temperature.isFinite
      ? label
      : '$label · ${temperature.round()} °C';
}

String _dayMonth(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';
