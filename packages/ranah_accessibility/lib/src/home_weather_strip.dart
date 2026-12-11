import 'package:flutter/material.dart';

import 'ranah_glass_bento_card.dart';
import 'ranah_theme_system.dart';
import 'ranah_weather_icon.dart';
import 'weather_ambient_backdrop.dart';

/// Verified BMKG forecast for the Home dashboard.
///
/// Every field comes from the cached ADM4 payload. When no usable interval
/// exists, [notice] carries the honest state instead of fabricated numbers.
@immutable
class HomeForecast {
  const HomeForecast({
    required this.location,
    required this.condition,
    this.temperature,
    this.humidity,
    this.windSpeed,
    this.nextTime,
    this.nextCondition,
    this.nextTemperature,
    this.updatedAt,
    this.isStale = false,
    this.notice,
    this.areaLabel,
    this.days = const [],
    this.periods = const [],
  });

  const HomeForecast.notice(this.notice)
    : location = '',
      areaLabel = null,
      condition = '',
      temperature = null,
      humidity = null,
      windSpeed = null,
      nextTime = null,
      nextCondition = null,
      nextTemperature = null,
      updatedAt = null,
      isStale = false,
      days = const [],
      periods = const [];

  final String location;
  final String condition;
  final double? temperature;
  final int? humidity;
  final double? windSpeed;
  final DateTime? nextTime;
  final String? nextCondition;
  final double? nextTemperature;
  final DateTime? updatedAt;
  final bool isStale;
  final String? notice;

  /// Short label for the ADM4 selector, e.g. `Padang, Sumbar`.
  final String? areaLabel;

  /// Real daily aggregates, capped by whatever BMKG actually returned.
  final List<HomeForecastDay> days;
  final List<HomeForecastPeriod> periods;

  bool get hasData => notice == null;
}

typedef HomeForecastPeriod = ({
  DateTime time,
  String condition,
  double? temperature,
});

/// One calendar day folded from real BMKG 3-hourly intervals.
@immutable
class HomeForecastDay {
  const HomeForecastDay({
    required this.date,
    required this.condition,
    this.high,
    this.low,
  });

  final DateTime date;
  final String condition;
  final double? high;
  final double? low;

  String get label => homeForecastDayLabel(date);

  bool get isRainy {
    final value = condition.toLowerCase();
    return value.contains('hujan') || value.contains('petir');
  }
}

String homeForecastDayLabel(DateTime date) =>
    const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'][date.weekday - 1];

/// Folds real BMKG 3-hourly periods into calendar days. Never invents a day.
List<HomeForecastDay> homeForecastDays(Iterable<HomeForecastPeriod> periods) {
  final grouped = <DateTime, List<HomeForecastPeriod>>{};
  for (final period in periods) {
    final time = period.time.toLocal();
    grouped
        .putIfAbsent(
          DateTime(time.year, time.month, time.day),
          () => <HomeForecastPeriod>[],
        )
        .add(period);
  }
  final days = <HomeForecastDay>[];
  for (final entry in grouped.entries) {
    var representative = entry.value.first;
    for (final period in entry.value) {
      final distance = (period.time.toLocal().hour - 12).abs();
      final best = (representative.time.toLocal().hour - 12).abs();
      if (distance < best) representative = period;
    }
    double? high;
    double? low;
    for (final period in entry.value) {
      final temperature = period.temperature;
      if (temperature == null || !temperature.isFinite) continue;
      if (high == null || temperature > high) high = temperature;
      if (low == null || temperature < low) low = temperature;
    }
    days.add(
      HomeForecastDay(
        date: entry.key,
        condition: representative.condition,
        high: high,
        low: low,
      ),
    );
  }
  days.sort((a, b) => a.date.compareTo(b.date));
  return days;
}

/// Full-width weather dashboard: current conditions left, next period right.
class HomeWeatherStrip extends StatelessWidget {
  const HomeWeatherStrip({
    required this.forecast,
    required this.onTap,
    super.key,
  });

  final Future<HomeForecast>? forecast;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (forecast == null) return const SizedBox.shrink();
    return FutureBuilder<HomeForecast>(
      future: forecast,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final message =
            data?.notice ??
            switch (snapshot.connectionState) {
              ConnectionState.waiting => 'Memuat prakiraan BMKG…',
              _ when snapshot.hasError => 'Prakiraan belum dapat dimuat.',
              _ => 'Prakiraan belum tersedia.',
            };
        final loaded = data != null && data.hasData;
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 720;
            return RanahGlassBentoCard(
              onTap: onTap,
              translucent: true,
              padding: EdgeInsets.zero,
              radius: 20,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _SkyFill(
                      child: RanahLivingWeatherSky(
                        condition: loaded ? data.condition : null,
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? 22 : 18,
                      vertical: 20,
                    ),
                    child: loaded
                        ? _current(context, data, wide)
                        : _message(context, message),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Kept tiny: the sky is decorative and never intercepts the card tap.
class _SkyFill extends StatelessWidget {
  const _SkyFill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: RepaintBoundary(child: child));
}

Widget _current(BuildContext context, HomeForecast data, bool wide) {
  final tokens = context.ranah;
  final temperature = data.temperature;
  final humidity = data.humidity;
  final wind = data.windSpeed;
  final nextTime = data.nextTime;
  final nextCondition = data.nextCondition;
  final nextTemperature = data.nextTemperature;
  final meta = Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Icon(Icons.place_outlined, size: 13, color: tokens.textMuted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              data.location,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 10,
        runSpacing: 2,
        children: [
          Text(
            temperature != null && temperature.isFinite
                ? '${temperature.round()}°C'
                : '--°C',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 42,
              height: 1,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.6,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            data.condition,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              letterSpacing: -.2,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          if (humidity != null)
            _Tone(
              icon: Icons.water_drop_outlined,
              label: 'Kelembapan $humidity%',
            ),
          if (wind != null && wind.isFinite)
            _Tone(
              icon: Icons.air_rounded,
              label: 'Angin ${wind.toStringAsFixed(1)} km/jam',
            ),
          if (data.isStale)
            _Tone(
              icon: Icons.schedule_rounded,
              label: 'Data tersimpan',
              tone: tokens.warningText,
            ),
        ],
      ),
    ],
  );
  final next = Column(
    crossAxisAlignment: wide
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        nextTime == null
            ? 'Prakiraan berikutnya'
            : 'Prakiraan ${homeForecastTime(nextTime)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: tokens.textMuted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: .4,
        ),
      ),
      const SizedBox(height: 8),
      if (nextCondition == null)
        Text(
          'Belum tersedia',
          style: TextStyle(color: tokens.textSecondary, fontSize: 12),
        )
      else
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            RanahWeatherIcon(condition: nextCondition, size: 30),
            const SizedBox(width: 8),
            Text(
              nextTemperature != null && nextTemperature.isFinite
                  ? '${nextTemperature.round()}°C'
                  : '--°C',
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 23,
                height: 1.1,
                fontWeight: FontWeight.w700,
                letterSpacing: -.4,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                nextCondition,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      if (data.updatedAt case final updatedAt?) ...[
        const SizedBox(height: 8),
        Text(
          'Sumber: BMKG · ${homeForecastTime(updatedAt)}',
          style: TextStyle(color: tokens.textMuted, fontSize: 10.5),
        ),
      ],
      const SizedBox(height: 10),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Prakiraan lengkap',
            style: TextStyle(
              color: tokens.accent,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 3),
          Icon(Icons.arrow_forward_rounded, size: 12, color: tokens.accent),
        ],
      ),
    ],
  );
  if (!wide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RanahWeatherIcon(condition: data.condition, size: 58),
            const SizedBox(width: 14),
            Expanded(child: meta),
          ],
        ),
        const SizedBox(height: 14),
        next,
      ],
    );
  }
  return Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      RanahWeatherIcon(condition: data.condition, size: 64),
      const SizedBox(width: 16),
      Expanded(flex: 5, child: meta),
      const SizedBox(width: 20),
      Expanded(
        flex: 3,
        child: Align(alignment: Alignment.centerRight, child: next),
      ),
    ],
  );
}

Widget _message(BuildContext context, String message) {
  final tokens = context.ranah;
  return Row(
    children: [
      Icon(Icons.cloud_outlined, size: 24, color: tokens.textMuted),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          message,
          style: TextStyle(color: tokens.textSecondary, fontSize: 14),
        ),
      ),
    ],
  );
}

class _Tone extends StatelessWidget {
  const _Tone({required this.icon, required this.label, this.tone});

  final IconData icon;
  final String label;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ranah;
    final color = tone ?? tokens.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: tokens.blendColor(
          RanahThemeTokens.light.surfaceSubtle,
          RanahThemeTokens.dark.textPrimary.withValues(alpha: .06),
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tokens.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

String homeForecastTime(DateTime time) {
  final local = time.toLocal();
  final clock =
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  return '${local.day}/${local.month}, $clock';
}

String homeForecastCondition(String condition, double? temperature) =>
    temperature != null && temperature.isFinite
    ? '$condition \u00b7 ${temperature.round()} \u00b0C'
    : condition;
